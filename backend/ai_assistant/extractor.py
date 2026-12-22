"""Module ai_assistant/extractor.py: backend logic for Student Content Hub."""
import os
import re
import xml.etree.ElementTree as ET
import zipfile
from typing import Any, Dict, List

from pypdf import PdfReader

from .models import ResourceTextCache

MAX_PAGE_CHARS = 8000
MAX_FULL_TEXT_CHARS = 80000
MAX_TEXT_CHUNK_CHARS = 2500

TEXT_EXTENSIONS = {
    'txt', 'md', 'csv', 'json', 'log', 'rtf', 'py', 'dart', 'java', 'html', 'css',
}
IMAGE_EXTENSIONS = {'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'svg'}


def _clean_text(text: str) -> str:
    text = text.replace('\x00', ' ')
    lines = [re.sub(r'[ \t]+', ' ', ln).strip() for ln in text.splitlines()]
    cleaned = '\n'.join(ln for ln in lines if ln)
    return cleaned.strip()


def _chunk_text_to_pages(text: str, chunk_size: int = MAX_TEXT_CHUNK_CHARS) -> List[Dict[str, Any]]:
    cleaned = _clean_text(text)
    if not cleaned:
        return []
    pages: List[Dict[str, Any]] = []
    idx = 0
    page_num = 1
    while idx < len(cleaned) and page_num <= 50:
        end = min(idx + chunk_size, len(cleaned))
        if end < len(cleaned):
            newline_pos = cleaned.rfind('\n', idx, end)
            if newline_pos > idx + chunk_size // 2:
                end = newline_pos
        pages.append({'page': page_num, 'text': cleaned[idx:end].strip()})
        idx = end
        page_num += 1
    return pages


def _extract_pdf(file_path: str) -> List[Dict[str, Any]]:
    reader = PdfReader(file_path)
    pages: List[Dict[str, Any]] = []
    for i, page in enumerate(reader.pages[:120], start=1):
        try:
            raw = page.extract_text() or ''
        except Exception:
            raw = ''
        cleaned = _clean_text(raw)[:MAX_PAGE_CHARS]
        pages.append({'page': i, 'text': cleaned})
    return pages


def _extract_docx(file_path: str) -> List[Dict[str, Any]]:
    paragraphs: List[str] = []
    with zipfile.ZipFile(file_path, 'r') as zf:
        if 'word/document.xml' in zf.namelist():
            xml_bytes = zf.read('word/document.xml')
            root = ET.fromstring(xml_bytes)
            for p in root.iter():
                if p.tag.endswith('}p'):
                    texts = [t.text for t in p.iter() if t.tag.endswith('}t') and t.text]
                    if texts:
                        paragraphs.append(''.join(texts))
    return _chunk_text_to_pages('\n'.join(paragraphs))


def _extract_pptx(file_path: str) -> List[Dict[str, Any]]:
    slides: List[Dict[str, Any]] = []
    with zipfile.ZipFile(file_path, 'r') as zf:
        slide_names = [
            name for name in zf.namelist()
            if re.match(r'^ppt/slides/slide\d+\.xml$', name)
        ]

        def slide_sort_key(name: str) -> int:
            m = re.search(r'slide(\d+)\.xml$', name)
            return int(m.group(1)) if m else 0

        for idx, name in enumerate(sorted(slide_names, key=slide_sort_key)[:120], start=1):
            root = ET.fromstring(zf.read(name))
            texts = [t.text.strip() for t in root.iter() if t.tag.endswith('}t') and t.text and t.text.strip()]
            slide_text = _clean_text('\n'.join(texts))[:MAX_PAGE_CHARS]
            slides.append({'page': idx, 'text': slide_text})
    return slides


def _extract_xlsx(file_path: str) -> List[Dict[str, Any]]:
    pages: List[Dict[str, Any]] = []
    with zipfile.ZipFile(file_path, 'r') as zf:
        shared_strings: List[str] = []
        if 'xl/sharedStrings.xml' in zf.namelist():
            root = ET.fromstring(zf.read('xl/sharedStrings.xml'))
            for si in root.iter():
                if si.tag.endswith('}si'):
                    parts = [t.text for t in si.iter() if t.tag.endswith('}t') and t.text]
                    shared_strings.append(''.join(parts))

        sheet_names = sorted(
            name for name in zf.namelist()
            if re.match(r'^xl/worksheets/sheet\d+\.xml$', name)
        )
        for idx, name in enumerate(sheet_names[:30], start=1):
            root = ET.fromstring(zf.read(name))
            rows_text: List[str] = []
            for row in root.iter():
                if row.tag.endswith('}row'):
                    vals: List[str] = []
                    for cell in row:
                        if not cell.tag.endswith('}c'):
                            continue
                        cell_type = cell.attrib.get('t', '')
                        val_el = next((c for c in cell if c.tag.endswith('}v')), None)
                        if val_el is not None and val_el.text is not None:
                            if cell_type == 's':
                                try:
                                    vals.append(shared_strings[int(val_el.text)])
                                except (ValueError, IndexError):
                                    vals.append(val_el.text)
                            else:
                                vals.append(val_el.text)
                    if vals:
                        rows_text.append(' | '.join(vals))
            pages.append({'page': idx, 'text': _clean_text('\n'.join(rows_text))[:MAX_PAGE_CHARS]})
    return pages


def extract_resource_content(resource) -> ResourceTextCache:
    """
    Extracts and caches page-level text for a Resource's latest version.
    Reuses cached text if file_hash has not changed.
    """
    latest_version = resource.versions.order_by('-version_number').first()
    file_hash = (latest_version.file_hash if latest_version else '') or resource.file_hash or ''
    file_type = ''
    if latest_version and latest_version.file:
        ext = os.path.splitext(latest_version.file.name)[1].lower().replace('.', '')
        file_type = latest_version.file_type or ext

    existing = ResourceTextCache.objects.filter(resource=resource).first()
    if existing and existing.file_hash == file_hash and existing.extraction_status != 'error':
        return existing

    pages: List[Dict[str, Any]] = []
    status_flag = 'ok'

    if not latest_version or not latest_version.file:
        status_flag = 'no_file'
    else:
        try:
            file_path = latest_version.file.path
            if not os.path.exists(file_path):
                status_flag = 'missing_file'
            elif file_type == 'pdf':
                pages = _extract_pdf(file_path)
            elif file_type == 'docx':
                pages = _extract_docx(file_path)
            elif file_type == 'pptx':
                pages = _extract_pptx(file_path)
            elif file_type == 'xlsx':
                pages = _extract_xlsx(file_path)
            elif file_type in TEXT_EXTENSIONS:
                with open(file_path, 'rb') as fh:
                    raw_bytes = fh.read(MAX_FULL_TEXT_CHARS * 2)
                try:
                    decoded = raw_bytes.decode('utf-8')
                except UnicodeDecodeError:
                    decoded = raw_bytes.decode('latin-1', errors='replace')
                pages = _chunk_text_to_pages(decoded)
            elif file_type in IMAGE_EXTENSIONS:
                status_flag = 'image_only'
            else:
                status_flag = 'unsupported_binary'
        except Exception:
            status_flag = 'error'

    if status_flag == 'ok' and not any(p.get('text') for p in pages):
        status_flag = 'no_extractable_text'

    combined_parts = []
    if resource.title:
        combined_parts.append(f"Title: {resource.title}")
    if resource.course_code:
        combined_parts.append(f"Course: {resource.course_code}")
    if resource.description:
        combined_parts.append(f"Description: {resource.description}")
    for p in pages:
        if p.get('text'):
            combined_parts.append(f"[Page {p['page']}]\n{p['text']}")

    full_text = '\n\n'.join(combined_parts)[:MAX_FULL_TEXT_CHARS]

    cache, _ = ResourceTextCache.objects.update_or_create(
        resource=resource,
        defaults={
            'file_hash': file_hash,
            'file_type': file_type,
            'total_pages': len(pages),
            'pages_json': pages,
            'full_text': full_text,
            'extraction_status': status_flag,
        },
    )
    return cache


def extract_raw_file_text(file_path: str, filename: str) -> Dict[str, Any]:
    """Extract text from an ad-hoc uploaded document (PDF, DOCX, PPTX, XLSX, or text)."""
    ext = os.path.splitext(filename or file_path)[1].lower().lstrip('.')
    pages: List[Dict[str, Any]] = []
    status_flag = 'ok'

    try:
        if ext == 'pdf':
            pages = _extract_pdf(file_path)
        elif ext in {'docx', 'doc'}:
            pages = _extract_docx(file_path)
        elif ext in {'pptx', 'ppt'}:
            pages = _extract_pptx(file_path)
        elif ext in {'xlsx', 'xls'}:
            pages = _extract_xlsx(file_path)
        elif ext in TEXT_EXTENSIONS:
            with open(file_path, 'rb') as f:
                raw_bytes = f.read(MAX_FULL_TEXT_CHARS * 2)
            decoded = raw_bytes.decode('utf-8', errors='replace')
            pages = _chunk_text_to_pages(decoded)
        elif ext in IMAGE_EXTENSIONS:
            status_flag = 'image_only'
        else:
            status_flag = 'unsupported_binary'
    except Exception:
        status_flag = 'error'

    if status_flag == 'ok' and not any(p.get('text') for p in pages):
        status_flag = 'no_extractable_text'

    combined_parts = [f"[Page {p['page']}]\n{p['text']}" for p in pages if p.get('text')]
    full_text = '\n\n'.join(combined_parts)[:MAX_FULL_TEXT_CHARS]
    return {
        'filename': filename,
        'file_type': ext,
        'total_pages': len(pages),
        'extraction_status': status_flag,
        'full_text': full_text,
    }

