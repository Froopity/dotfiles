-- Prefer a nearby .venv over the git root so nested projects apps) pick up their own interpreter.
return {
  root_markers = {
    'ty.toml',
    'pyproject.toml',
    'setup.py',
    'setup.cfg',
    'requirements.txt',
    '.venv',
    '.git',
  },
}
