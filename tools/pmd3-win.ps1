$py = "C:\Users\34864\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe"
if (-not (Test-Path $py)) { "bundled python not found"; exit 1 }
& $py -m pip --version
& $py -m pip install --proxy http://127.0.0.1:7890 -q pymobiledevice3 2>&1 | Select-Object -Last 3
& $py -c "import pymobiledevice3; print('ok')"
