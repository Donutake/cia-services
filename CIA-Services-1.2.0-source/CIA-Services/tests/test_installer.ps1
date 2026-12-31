# Windows PowerShell 5.1. No network, game, or external plugins required.
$ErrorActionPreference='Stop'
$rootPath=Join-Path (Split-Path -Parent $PSScriptRoot) 'source\CIA Services'
$setup=Join-Path $rootPath 'support\CIA-Services-Installer.ps1'
$errors=$null;$tokens=$null
$ast=[System.Management.Automation.Language.Parser]::ParseFile($setup,[ref]$tokens,[ref]$errors)
if($errors.Count){throw ($errors | Out-String)}
$testDir=Join-Path ([IO.Path]::GetTempPath()) ('CIA test '+[guid]::NewGuid().ToString('N'))
$oldLocal=$env:LOCALAPPDATA
try{
 $env:LOCALAPPDATA=Join-Path $testDir 'settings'
 $Runner=Join-Path $testDir 'VODKA test'
 [void](New-Item -ItemType Directory -Path $Runner -Force)
 # Load functions without the menu. Keep the script location for PSScriptRoot.
 $copy=Join-Path $testDir 'CIA Services'
 Copy-Item -LiteralPath $rootPath -Destination $copy -Recurse
 $lib=Join-Path $copy 'support\test-functions.ps1'
 $raw=Get-Content -LiteralPath $setup -Raw
 $offset=$raw.IndexOf('$Lang=if((Read-Setting')
 if($offset -lt 0){throw 'Menu start missing'}
 Set-Content -LiteralPath $lib -Value $raw.Substring(0,$offset) -Encoding UTF8
 . $lib
 $State=Join-Path $Runner '.cia-services'
 $Lang='en'
 function Confirm-Step {return $true}
 function Ensure-Closed {}
 function Get-PackageArchive {throw 'Network call during offline test'}
 if(Test-Newer '1.0.0' $Version){throw 'Downgrade'}
 if(Test-Newer '' $Version){throw 'Missing install'}
 if(!(Test-Newer '1.2.0' '1.2.0-rc4')){throw 'Stable beats RC'}
 if(!(Test-Newer '1.10.0' '1.9.9')){throw 'Numeric comparison'}
 $example=@{tag_name='v1.0.0';assets=@(@{name='CIA-Services-1.0.0.zip';size=447567;browser_download_url='https://github.com/Donutake/cia-services/releases/download/v1.0.0/CIA-Services-1.0.0.zip'})}
 $info=Get-CiaRelease $example
 if($info.Version -ne '1.0.0' -or $info.Hash){throw 'Missing digest'}
 $example.assets[0].digest='sha256:'+('a'*64)
 if((Get-CiaRelease $example).Hash -ne ('a'*64)){throw 'Digest'}
 $example.prerelease=$true
 if(Get-CiaRelease $example){throw 'Unstable release'}
 $packages=@(Get-Packages)
 if($packages.Count -ne 2){throw 'Dependency list'}
 if(!(Test-PackageTarget $packages[0])){throw 'Clean VISE target rejected'}
 Add-Type -AssemblyName System.IO.Compression.FileSystem
 $sample=Join-Path $testDir 'sample'
 [void](New-Item -ItemType Directory -Path $sample)
 $marker=Join-Path $sample 'mod.json'
 Set-Content $marker 'test'
 $zipPath=Join-Path $testDir 'sample.zip'
 [IO.Compression.ZipFile]::CreateFromDirectory($sample,$zipPath)
 $spec=@{Marker='mod.json';Files=[pscustomobject]@{'mod.json'=(Get-FileHash $marker).Hash}}
 Expand-CheckedPackage $spec $zipPath (Join-Path $testDir 'good')
 $spec.Files.'mod.json'='invalid'
 $refused=$false
 try{Expand-CheckedPackage $spec $zipPath (Join-Path $testDir 'bad')}catch{$refused=$_.Exception.Message -like 'SHA-256 mismatch*'}
 if(!$refused){throw 'Corrupt dependency accepted'}
 # Create inert PE headers and non-empty text fixtures based on dependency paths.
 foreach($row in (Get-DependencyReport $Runner)){
  $dst=Join-Path $Runner $row.Path
  New-Parent $dst
  $bytes=New-Object byte[] 512
  $bytes[0]=77;$bytes[1]=90;$bytes[60]=64;$bytes[64]=80;$bytes[65]=69
  $bytes[68]=100;$bytes[69]=134;$bytes[88]=11;$bytes[89]=2
  [IO.File]::WriteAllBytes($dst,$bytes)
 }
 if(Test-PackageTarget $packages[0]){throw 'Would overwrite VISE'}
 if(Test-PackageTarget $packages[1]){throw 'Would mix Phone Kit builds'}
 if(@(Get-Groups | Where-Object {!$_.OK}).Count){throw 'Test dependencies incomplete'}
 $other=Join-Path $Runner 'scripts\my-other-mod.luau'
 Set-Content $other 'keep'
 [void](Invoke-CiaAction 'Install')
 $scriptPath=Join-Path $Runner 'scripts\cia_services.luau'
 $before=(Get-FileHash $scriptPath).Hash
 Set-Content $scriptPath 'damaged'
 [void](Invoke-CiaAction 'Repair')
 if((Get-FileHash $scriptPath).Hash -ne $before){throw 'Repair failed'}
 [void](Invoke-CiaAction 'Uninstall')
 if((Test-Path $scriptPath) -or !(Test-Path $other)){throw 'Uninstall scope'}
 Write-Host 'PASS setup, repair, uninstall, version protection and package integrity'
} finally {
 $env:LOCALAPPDATA=$oldLocal
 Remove-Item -LiteralPath $testDir -Recurse -Force -ErrorAction SilentlyContinue
}
