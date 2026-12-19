# Hide dot files and folders in the home folder (.ssh, .config, .local, ...)
# so Explorer does not show them. Runs after every chezmoi apply.
Get-ChildItem -Path $env:USERPROFILE -Force -Filter ".*" -ErrorAction SilentlyContinue |
  ForEach-Object { $_.Attributes = $_.Attributes -bor [IO.FileAttributes]::Hidden }
