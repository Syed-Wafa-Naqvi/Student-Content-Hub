from django.db import migrations


def normalize_departments(apps, schema_editor):
    Resource = apps.get_model('resources', 'Resource')
    Course = apps.get_model('resources', 'Course')
    User = apps.get_model('authentication', 'User')
    mapping = {
        'Software Engineering': 'SE',
        'International Relations': 'IR',
        'Information Technology': 'IT',
    }
    for old_val, new_val in mapping.items():
        Resource.objects.filter(department__iexact=old_val).update(department=new_val)
        Course.objects.filter(department__iexact=old_val).update(department=new_val)
        User.objects.filter(department__iexact=old_val).update(department=new_val)


class Migration(migrations.Migration):
    dependencies = [
        ('resources', '0009_resource_recording_permission_confirmed_and_more'),
        ('authentication', '0003_user_semester_alter_user_department'),
    ]

    operations = [
        migrations.RunPython(normalize_departments, migrations.RunPython.noop),
    ]
