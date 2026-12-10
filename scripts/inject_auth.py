with open('build/web/index.html', 'r', encoding='utf-8') as f:
    content = f.read()

auth_script = """
  <script>
    localStorage.setItem('cs_logged_in', 'true');
    localStorage.setItem('cs_uid', '4lkCxfH7aGYVKKbzlwVu08jwJIk2');
    localStorage.setItem('cs_name', 'Tanmay Bange');
    localStorage.setItem('cs_email', 'tanmay@vjti.ac.in');
    localStorage.setItem('cs_role', 'passenger');
  </script>
"""

target = '<script src="flutter_bootstrap.js"'
if 'localStorage.setItem' not in content and target in content:
    content = content.replace(target, auth_script + '  ' + target)
    with open('build/web/index.html', 'w', encoding='utf-8') as f:
        f.write(content)
    print("Injected auth script into build/web/index.html successfully.")
else:
    print("Already present or target not found.")
