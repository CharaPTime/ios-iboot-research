$py = "C:\Users\34864\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe"
"=== usbmux list ==="
& $py -m pymobiledevice3 usbmux list 2>&1 | Select-Object -First 25
"=== lockdownd info (关键字段) ==="
& $py -m pymobiledevice3 lockdownd info 2>&1 | Select-String -Pattern "ProductVersion|ProductType|ProductName|UniqueDeviceID|BuildVersion|HardwareModel|SerialNumber|DeviceName|CPUArchitecture" | ForEach-Object { $_.Line.Trim() }
