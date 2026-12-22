"""Module resources/utils.py: backend logic for Student Content Hub."""
import hashlib
import os
from django.core.exceptions import ValidationError


def calculate_file_hash(file_obj, chunk_size=8192):
    """
    Calculates the SHA-256 hash of a file object (e.g., UploadedFile).
    Reads the file in chunks to memory efficiently handle large files.
    """
    sha256_hash = hashlib.sha256()
    
    # Ensure pointer is at the beginning of the file
    if hasattr(file_obj, 'seek'):
        file_obj.seek(0)
        
    for chunk in iter(lambda: file_obj.read(chunk_size), b""):
        sha256_hash.update(chunk)
        
    # Reset pointer back to the beginning after reading
    if hasattr(file_obj, 'seek'):
        file_obj.seek(0)
        
    return sha256_hash.hexdigest()


def validate_file_extension_and_size(file_obj):
    """
    Validates that the uploaded file meets the application constraints:
    - Allowed extensions: .pdf, .jpg, .jpeg, .png
    - Max size: ~20 MB (20 * 1024 * 1024 bytes)
    """
    allowed_extensions = [
        '.pdf', '.doc', '.docx', '.ppt', '.pptx', '.xls', '.xlsx', '.txt', '.rtf', '.odt', '.csv',
        '.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.svg'
    ]
    max_file_size = 20 * 1024 * 1024  # 20 MB

    # Check file size
    if file_obj.size > max_file_size:
        raise ValidationError(
            f"File size exceeds the maximum limit of 20 MB. Current size: {file_obj.size / (1024 * 1024):.2f} MB."
        )

    # Check file extension
    ext = os.path.splitext(file_obj.name)[1].lower()
    if ext not in allowed_extensions:
        raise ValidationError(
            f"Unsupported file extension '{ext}'. Allowed extensions are: {', '.join(allowed_extensions)}"
        )


def format_api_response(success=True, message="", data=None, errors=None, status_code=200):
    """
    Standardized format for consistent error and success responses across the DRF project.
    Matches requirement: `{"success":false,"message":"…","errors":{…}}`
    """
    response_payload = {
        "success": success,
        "message": message,
    }
    
    if data is not None:
        response_payload["data"] = data
        
    if errors is not None:
        response_payload["errors"] = errors
        
    return response_payload