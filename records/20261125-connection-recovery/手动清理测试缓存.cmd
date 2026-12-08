@echo off
rem Fixed, verified generated test-cache paths only. Run manually after tests finish.
if exist "D:\HVIDEO\Fultter_pad\build\test_cache" rmdir /s /q "D:\HVIDEO\Fultter_pad\build\test_cache"
if exist "D:\HVIDEO\Fultter_pad\build\unit_test_assets" rmdir /s /q "D:\HVIDEO\Fultter_pad\build\unit_test_assets"
if exist "D:\HVIDEO\Fultter_pad\build\test_cache" exit /b 1
if exist "D:\HVIDEO\Fultter_pad\build\unit_test_assets" exit /b 1
echo Test caches removed.
