[CmdletBinding()]
param(
 [ValidateSet('Menu','Install','Repair','Verify','Diagnostic','Suspend','Resume','Uninstall')][string]$Action='Menu',
 [string]$Target=''
)
$ErrorActionPreference='Stop'
$Root=Split-Path -Parent $PSScriptRoot
$Payload=Join-Path $Root 'payload'
$Version='1.2.0'
$ViseUrl='https://github.com/letilav0/VISE/releases'
$PhoneKitUrl='https://github.com/dazacode/phone-kit/releases'
$Owned=@(
 'scripts\cia_services.luau',
 'scripts\lib\cia_services_extraction.luau',
 'scripts\lib\cia_services_crate.luau',
 'scripts\lib\cia_services_near.luau',
 'scripts\lib\cia_services_rental.luau',
 'scripts\lib\cia_services_outfits.luau',
 'scripts\lib\cia_services_update.luau',
 'scripts\lib\cia_services_sites.luau',
 'scripts\lib\cia_services_map_profile.luau',
 'scripts\media\cia_services',
 'scripts\phone_kit\apps\cia-services'
)
# Exact known Leonida prototypes only. Existing dealerships, Wallet, other mods,
# the game's saves and scripts\.data are deliberately excluded.
$Legacy=@(
 'scripts\leonida_special_service.luau',
 'scripts\lib\leonida_cia_sites.luau',
 'scripts\media\leonida\cia',
 'scripts\phone_kit\apps\leonida-motors',
 'scripts\leonida_phone.luau','scripts\leonida_motors.luau',
 'scripts\leonida_car_service.luau','scripts\leonida_payment_probe.luau',
 'scripts\leonida_special_test.luau','scripts\leonida_vehicle_probe.luau','scripts\leonida_reperage.luau',
 'scripts\leonida_registration_trace.luau','scripts\leonida_livraison_reperage.luau',
 'plugins\leonida_registration_trace.asi',
 'scripts\media\leonida\vip-delivery.png','scripts\media\leonida\vip_v9',
 'scripts\media\leonida\cia_v10'
)
# ---------------------------------------------------------------- Interface --
# English is the default; French is one key away and is remembered.
function T([string]$en,[string]$fr) {if($script:Lang -eq 'fr'){return $fr};return $en}
$Width=74
$Interactive=!([Console]::IsInputRedirected -or [Console]::IsOutputRedirected)
function Say([string]$text,[string]$color='Gray') {Write-Host ('  '+$text) -ForegroundColor $color}
function Clear-Screen {if($Interactive){try{Clear-Host}catch{}}else{Write-Host ''}}
function Show-Header([string]$title='') {
 Clear-Screen
 $right="Setup $Version"
 $first='  CIA SERVICES'
 $tagline='  '+(T 'Play as a CIA agent and call in support from your phone.' 'Incarnez un agent de la CIA et demandez du renfort par téléphone.')
 $second='  '+(T 'Vehicle rentals | Weapons crates | Clear wanted level | Extraction' 'Location de véhicules | Caisses d''armes | Fin de poursuite | Extraction')
 Write-Host ''
 Write-Host ('  ╔'+('═'*$Width)+'╗') -ForegroundColor DarkCyan
 Write-Host '  ║' -NoNewline -ForegroundColor DarkCyan
 Write-Host $first.PadRight($Width-$right.Length-2) -NoNewline -ForegroundColor White
 Write-Host ($right+'  ') -NoNewline -ForegroundColor DarkGray
 Write-Host '║' -ForegroundColor DarkCyan
 Write-Host '  ║' -NoNewline -ForegroundColor DarkCyan
 Write-Host $tagline.PadRight($Width) -NoNewline -ForegroundColor Cyan
 Write-Host '║' -ForegroundColor DarkCyan
 Write-Host '  ║' -NoNewline -ForegroundColor DarkCyan
 Write-Host $second.PadRight($Width) -NoNewline -ForegroundColor Gray
 Write-Host '║' -ForegroundColor DarkCyan
 Write-Host ('  ╚'+('═'*$Width)+'╝') -ForegroundColor DarkCyan
 if($title){Show-Section $title}
}
function Show-Section([string]$title) {
 Write-Host ''
 Write-Host ('  '+$title.ToUpperInvariant()+' ') -NoNewline -ForegroundColor Cyan
 Write-Host ('─'*[Math]::Max(4,$Width-$title.Length+1)) -ForegroundColor DarkCyan
}
# State is always written in words as well as in colour.
function Show-Status([string]$state,[string]$name,[string]$detail='') {
 $row=@{
  ok=@('●',(T 'Ready' 'Prêt'),'Green');missing=@('○',(T 'Missing' 'Manquant'),'Yellow')
  bad=@('×',(T 'Problem' 'Problème'),'Red');off=@('○',(T 'Not installed' 'Non installé'),'Gray')
  update=@('●',(T 'Update ready' 'Mise à jour'),'Yellow');paused=@('○',(T 'Suspended' 'Suspendu'),'Yellow')
 }[$state]
 Write-Host ('  '+$row[0]+' ') -NoNewline -ForegroundColor $row[2]
 Write-Host $name.PadRight(14) -NoNewline -ForegroundColor White
 Write-Host $row[1].PadRight(15) -NoNewline -ForegroundColor $row[2]
 Write-Host $detail -ForegroundColor DarkGray
}
function Show-Box([string[]]$lines,[string]$color='Yellow') {
 Write-Host ''
 Write-Host ('  ┌'+('─'*$Width)+'┐') -ForegroundColor $color
 foreach($line in $lines){
  Write-Host '  │ ' -NoNewline -ForegroundColor $color
  Write-Host $line.PadRight($Width-2) -NoNewline -ForegroundColor White
  Write-Host ' │' -ForegroundColor $color
 }
 Write-Host ('  └'+('─'*$Width)+'┘') -ForegroundColor $color
}
function Shorten([string]$text,[int]$max) {
 if($text.Length -le $max){return $text}
 return $text.Substring(0,[int]($max/3))+'...'+$text.Substring($text.Length-($max-3-[int]($max/3)))
}
# Items: @{Id=;Key=;Text=;Note=}. Arrow keys + Enter, or the key on its own.
function Select-Menu([object[]]$items,[int]$selected=0) {
 Write-Host ''
 if(!$Interactive){
  foreach($i in $items){Write-Host ('   ['+$i.Key+']  '+$i.Text)}
  while($true){
   $line=Read-Host ('  '+(T 'Select' 'Choix'))
   if($null -eq $line){throw 'No input available.'}
   foreach($i in $items){if($i.Key -eq $line.Trim()){return $i.Id}}
   Say (T 'Invalid selection.' 'Choix non valide.') 'Yellow'
  }
 }
 $draw={
  for($n=0;$n -lt $items.Count;$n++){
   $i=$items[$n]
   $text='  '+$i.Key+'   '+([string]$i.Text)
   $note=[string]$i.Note
   if($n -eq $selected){
    Write-Host '  ►' -NoNewline -ForegroundColor Cyan
    Write-Host ($text.PadRight($Width-$note.Length-1)+$note+' ') -ForegroundColor Black -BackgroundColor Cyan
   }else{
    Write-Host '   ' -NoNewline
    Write-Host $text.PadRight($Width-$note.Length-1) -NoNewline -ForegroundColor Gray
    Write-Host ($note+' ') -ForegroundColor DarkGray
   }
  }
  Write-Host ''
  Write-Host ('   '+(T '↑ ↓ and Enter, or press the key shown' '↑ ↓ puis Entrée, ou la touche indiquée')) -ForegroundColor DarkGray
 }
 $cursor=$true
 try{$cursor=[Console]::CursorVisible;[Console]::CursorVisible=$false}catch{}
 try{
  & $draw
  while($true){
   $key=[Console]::ReadKey($true)
   if($key.Key -eq 'Enter'){return $items[$selected].Id}
   if($key.Key -eq 'UpArrow'){$selected=($selected+$items.Count-1)%$items.Count}
   elseif($key.Key -eq 'DownArrow'){$selected=($selected+1)%$items.Count}
   elseif($key.Key -eq 'Escape'){foreach($i in $items){if($i.Key -eq '0'){return $i.Id}};continue}
   else{
    foreach($i in $items){if([string]$i.Key -eq [string]$key.KeyChar){return $i.Id}}
    continue
   }
   # Counted back from the end, so it still works if the window scrolled.
   [Console]::SetCursorPosition(0,[Math]::Max(0,[Console]::CursorTop-$items.Count-2))
   & $draw
  }
 }finally{try{[Console]::CursorVisible=$cursor}catch{}}
}
function Confirm-Step([string]$question,[bool]$default=$false) {
 $hint=if($default){T '[Y/n]' '[O/n]'}else{T '[y/N]' '[o/N]'}
 while($true){
  $answer=([string](Read-Host ('  '+$question+' '+$hint))).Trim()
  if($answer -eq ''){return $default}
  if($answer -match '^(y|yes|o|oui)$'){return $true}
  if($answer -match '^(n|no|non)$'){return $false}
 }
}
function Wait-Enter {[void](Read-Host ('  '+(T 'Press Enter to continue' 'Appuyez sur Entrée pour continuer')))}
# Returns the key pressed within the delay, or an empty string.
function Read-KeyFor([int]$milliseconds) {
 $until=[DateTime]::UtcNow.AddMilliseconds($milliseconds)
 while([DateTime]::UtcNow -lt $until){
  if([Console]::KeyAvailable){
   $key=[Console]::ReadKey($true)
   if($key.Key -eq 'Escape'){return '0'}
   return ([string]$key.KeyChar).ToUpperInvariant()
  }
  Start-Sleep -Milliseconds 60
 }
 return ''
}
# ----------------------------------------------------------------- Settings --
$DataDir=Join-Path $env:LOCALAPPDATA 'CIA Services'
$ReportDir=Join-Path $DataDir 'Crash Reports'
function Read-Setting([string]$name) {
 try{return ([string](Get-Content -LiteralPath (Join-Path $DataDir $name) -Raw -ErrorAction Stop)).Trim()}catch{return ''}
}
function Save-Setting([string]$name,[string]$value) {
 try{
  [void](New-Item -ItemType Directory -Path $DataDir -Force)
  Set-Content -LiteralPath (Join-Path $DataDir $name) -Value $value -Encoding UTF8
 }catch{}
}
# support\project.json names the GitHub repository. Only a plain owner/name is
# accepted; without one, no report page is offered.
function Get-ReportPage {
 try{
  $repo=[string](Get-Content -LiteralPath (Join-Path $PSScriptRoot 'project.json') -Raw -ErrorAction Stop | ConvertFrom-Json).repository
  if($repo -match '^[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9._-]+$'){return "https://github.com/$repo/issues/new?template=crash.yml"}
 }catch{}
 return ''
}
function Open-Page([string]$url) {
 try{Start-Process -FilePath $url -ErrorAction Stop}
 catch{Say ((T 'Browser unavailable. Open this page yourself: ' 'Navigateur indisponible. Ouvrez cette page : ')+$url) 'Yellow'}
}
function Is-Runner([string]$p) {
 if ([string]::IsNullOrWhiteSpace($p)) {return $false}
 if ((Test-Path -LiteralPath (Join-Path $p 'vodka.exe') -PathType Leaf) -or
     (Test-Path -LiteralPath (Join-Path $p 'vodka-launcher.exe') -PathType Leaf)) {return $true}
 return ((Test-Path -LiteralPath (Join-Path $p 'vise_core.dll') -PathType Leaf) -and
         (Test-Path -LiteralPath (Join-Path $p 'scripts') -PathType Container) -and
         (Test-Path -LiteralPath (Join-Path $p 'plugins') -PathType Container))
}
function Resolve-CiaLauncherFolder([string]$PathValue) {
 if ([string]::IsNullOrWhiteSpace($PathValue)) {return}
 try {
  $candidate=[Environment]::ExpandEnvironmentVariables($PathValue.Trim().Trim('"'))
  $item=Get-Item -LiteralPath $candidate -ErrorAction Stop
  if (!$item.PSIsContainer) {$item=$item.Directory}
  if ($item.Name -in @('scripts','plugins','mods')) {$item=$item.Parent}
  if (Is-Runner $item.FullName) {return $item.FullName}
 } catch {return}
}
# ----------------------------------------------------------- Finding VODKA --
function Find-Runners {
 $candidates=@()
 $candidates+=Read-Setting 'target.txt'
 $last=Join-Path $PSScriptRoot 'last-target.txt'
 if (Test-Path -LiteralPath $last) {$candidates+=Get-Content -LiteralPath $last -Raw}
 # The runner that the VODKA launcher itself is set to start.
 try{
  $config=Join-Path $env:APPDATA 'app.skuza.vodka\launcher-config.json'
  if(Test-Path -LiteralPath $config -PathType Leaf){
   $candidates+=[string](Get-Content -LiteralPath $config -Raw -ErrorAction Stop | ConvertFrom-Json).paths.larpExe
  }
 }catch{}
 $parent=Split-Path -Parent $Root
 $candidates+=@($env:VODKA_HOME,$env:VODKA_PATH,$Root,$parent)
 foreach ($proc in @(Get-Process -Name 'vodka','vodka-win64','vodka-launcher' -ErrorAction SilentlyContinue)) {
  if ($proc.Path) {$candidates+=$proc.Path}
 }
 foreach ($base in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')) {
  $apps=Get-ItemProperty -Path "$base\*" -ErrorAction SilentlyContinue
  foreach ($app in $apps) {if ($app.DisplayName -match 'VODKA') {$candidates+=$app.InstallLocation}}
 }
 $bases=@($parent,$HOME,$env:LOCALAPPDATA,$env:ProgramFiles,${env:ProgramFiles(x86)},"$HOME\Downloads","$HOME\Desktop","$env:LOCALAPPDATA\Programs")
 foreach ($disk in [System.IO.DriveInfo]::GetDrives()) {
  if ($disk.DriveType -eq 'Fixed' -and $disk.IsReady) {
   $bases+=$disk.RootDirectory.FullName
   foreach ($folder in @('Games','Jeux','Rockstar Games','XboxGames','SteamLibrary\steamapps\common')) {
    $bases+=Join-Path $disk.RootDirectory.FullName $folder
   }
  }
 }
 foreach ($base in @($bases | Where-Object {$_} | Select-Object -Unique)) {
  if (!(Test-Path -LiteralPath $base -PathType Container -ErrorAction SilentlyContinue)) {continue}
  $dirs=@(Get-ChildItem -LiteralPath $base -Directory -ErrorAction SilentlyContinue | Where-Object {$_.Name -match 'vodka|gta[ _-]*(6|vi)|grand theft auto'})
  foreach ($item in $dirs) {
   $candidates+=$item.FullName
   foreach ($sub in @('VODKA','vodka-win64','VODKA\vodka-win64')) {$candidates+=Join-Path $item.FullName $sub}
  }
 }
 @($candidates | Where-Object {$_} | Select-Object -Unique | ForEach-Object {Resolve-CiaLauncherFolder $_} | Where-Object {$_} | Select-Object -Unique)
}
function Get-Runner {
 if ($Target) {
  $resolved=Resolve-CiaLauncherFolder $Target
  if (!$resolved) {throw (T 'Invalid target. Select the VODKA folder containing vodka.exe.' 'Dossier non valide. Choisissez le dossier VODKA qui contient vodka.exe.')}
  return $resolved
 }
 # The folder confirmed last time is used again. Drop another folder onto INSTALL.cmd to override it.
 $known=Resolve-CiaLauncherFolder (Read-Setting 'target.txt')
 if($known){
  try {if(@(Get-Groups $known | Where-Object {!$_.OK}).Count -eq 0){return $known}} catch {}
 }
 Show-Header (T 'VODKA folder' 'Dossier VODKA')
 Say (T 'Looking for VODKA on this computer...' 'Recherche de VODKA sur cet ordinateur...')
 $found=@(Find-Runners)
 if($found.Count -eq 0){
  Show-Box @((T 'VODKA was not found automatically.' 'VODKA n''a pas été trouvé automatiquement.'),
   (T 'Show us the folder that contains vodka.exe.' 'Indiquez le dossier qui contient vodka.exe.'))
  return (Read-RunnerManually)
 }
 $items=@()
 # Rank all candidates before limiting the list. Keep discovery order for ties.
 $ranked=@(for($i=0;$i -lt $found.Count;$i++){
  try {$score=@(Get-Groups $found[$i] | Where-Object {$_.OK}).Count} catch {$score=0}
  [pscustomobject]@{Folder=$found[$i];Ready=$score;Index=$i}
 })
 $ranked=@($ranked | Sort-Object -Property @{Expression='Ready';Descending=$true},Index | Select-Object -First 8)
 $found=@($ranked | ForEach-Object {$_.Folder})
 for($n=0;$n -lt $found.Count;$n++){
  $ready=$ranked[$n].Ready
  $items+=@{Id=$found[$n];Key=[string]($n+1);Text=(Shorten $found[$n] 50);Note=("$ready/3 "+(T 'ready' 'prêts'))}
 }
 $items+=@{Id='none';Key='N';Text=(T 'None of these' 'Aucun de ces dossiers')}
 $items+=@{Id='cancel';Key='0';Text=(T 'Cancel' 'Annuler')}
 $title=if($found.Count -eq 1){T 'VODKA was found. Use this folder?' 'VODKA a été trouvé. Utiliser ce dossier ?'}else{T 'Several VODKA folders were found. Which one do you play with?' 'Plusieurs dossiers VODKA trouvés. Lequel utilisez-vous ?'}
 Write-Host '';Say $title 'White'
 $answer=Select-Menu $items
 if($answer -eq 'cancel'){return $null}
 if($answer -ne 'none'){Save-Setting 'target.txt' $answer;return $answer}
 # Manual selection appears only after the detected folders were refused.
 $answer=Select-Menu @(@{Id='manual';Key='M';Text=(T 'Select the folder manually' 'Choisir le dossier manuellement')},@{Id='cancel';Key='0';Text=(T 'Cancel' 'Annuler')})
 if($answer -eq 'manual'){return (Read-RunnerManually)}
 return $null
}
function Read-RunnerManually {
 while ($true) {
  Write-Host ''
  Say (T 'Drag the VODKA folder into this window, or paste its path.' 'Glissez le dossier VODKA dans cette fenêtre, ou collez son chemin.')
  $entry=Read-Host ('  '+(T 'Folder (Enter to cancel)' 'Dossier (Entrée pour annuler)'))
  if ([string]::IsNullOrWhiteSpace($entry)) {return $null}
  $resolved=Resolve-CiaLauncherFolder $entry
  if ($resolved) {Save-Setting 'target.txt' $resolved;return $resolved}
  Say (T 'vodka.exe is not in this folder.' 'vodka.exe ne se trouve pas dans ce dossier.') 'Yellow'
 }
}
# ------------------------------------------------------------- Safe changes --
function Ensure-Closed {
 $running=@(Get-Process -ErrorAction SilentlyContinue | Where-Object {$_.ProcessName -match '^(game_scarlett.*|phone-kit-host|vodka|vodka-win64|vodka-launcher)$'})
 if ($running.Count -gt 0) {throw ((T 'Close the game, the launcher and Phone Kit first: ' 'Fermez d''abord le jeu, le lanceur et Phone Kit : ')+($running.ProcessName -join ', '))}
}
function New-Parent([string]$p) {
 $dir=Split-Path -Parent $p
 if (!(Test-Path -LiteralPath $dir)) {[void](New-Item -ItemType Directory -Path $dir -Force)}
}
function Assert-PlainPath([string]$p) {
 # Do not write through links/junctions for mod-specific paths. Nonexistent
 # targets are checked through their nearest existing ancestors.
 $current=$p
 while ($current -and ($current -ne $Runner)) {
  if (Test-Path -LiteralPath $current) {
   $item=Get-Item -LiteralPath $current -Force
   if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {throw "Unsupported link or junction : $current"}
  }
  $next=Split-Path -Parent $current
  if ($next -eq $current) {break}
  $current=$next
 }
}
function Read-Manifest([string]$path=(Join-Path $PSScriptRoot 'manifest.json')) {
 $m=Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
 if ($m.release -ne $Version -or @($m.files).Count -lt 1) {throw 'Invalid manifest'}
 $allowed=@{}
 foreach ($f in $m.files) {
  $rel=([string]$f.path).Replace('/','\')
  if ([IO.Path]::IsPathRooted($rel) -or $rel.Contains('..') -or $allowed.ContainsKey($rel)) {throw "Invalid path : $rel"}
  $match=$false
  foreach ($o in $Owned) {if ($rel -eq $o -or $rel.StartsWith($o+'\',[StringComparison]::OrdinalIgnoreCase)) {$match=$true;break}}
  if (!$match) {throw "File outside supported scope : $rel"}
  $allowed[$rel]=$true
  $src=Join-Path $Payload $rel
  if (!(Test-Path -LiteralPath $src -PathType Leaf)) {throw "Missing file : $rel"}
  if ((Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -ne $f.sha256) {throw "Damaged archive : $rel"}
 }
 $actual=@(Get-ChildItem -LiteralPath $Payload -File -Recurse -Force)
 if ($actual.Count -ne $allowed.Count) {throw 'Extra files in payload'}
 foreach ($file in $actual) {
  $rel=$file.FullName.Substring($Payload.Length+1).Replace('/','\')
  if (!$allowed.ContainsKey($rel)) {throw "Undeclared file : $rel"}
 }
 return $m
}
# Inspect actual native runtime files (confirmed VODKA layout), without
# loading them, executing a game binary, changing config, or downloading code.
function Test-PeX64([string]$path) {
 $reader=$null;$stream=$null
 try {
  $stream=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
  if($stream.Length -lt 256){return $false}
  $reader=[IO.BinaryReader]::new($stream)
  if($reader.ReadUInt16() -ne 0x5A4D){return $false}
  [void]$stream.Seek(0x3c,[IO.SeekOrigin]::Begin)
  $offset=$reader.ReadUInt32()
  if($offset -lt 64 -or $offset -gt ($stream.Length-26)){return $false}
  [void]$stream.Seek($offset,[IO.SeekOrigin]::Begin)
  if($reader.ReadUInt32() -ne 0x4550){return $false}
  if($reader.ReadUInt16() -ne 0x8664){return $false}
  [void]$stream.Seek(($offset+24),[IO.SeekOrigin]::Begin)
  return ($reader.ReadUInt16() -eq 0x20b)
 } catch {return $false}
 finally {
  if($reader){$reader.Dispose()}elseif($stream){$stream.Dispose()}
 }
}
function Get-DependencyReport([string]$folder=$Runner) {
 $spec=@(
  @{Name='VODKA runtime';Path='vodka.exe';Pe=$true},
  @{Name='VISE core';Path='vise_core.dll';Pe=$true},
  @{Name='VISE Luau runtime';Path='plugins\vise-luau.asi';Pe=$true},
  @{Name='VISE prompt hub';Path='scripts\lib\prompt_hub.luau';Pe=$false},
  @{Name='VISE prompt helpers';Path='scripts\lib\prompt_helpers.luau';Pe=$false},
  @{Name='VISE Game UI library';Path='scripts\lib\game_ui.luau';Pe=$false},
  @{Name='Phone Kit host';Path='plugins\PhoneKit\phone-kit-host.exe';Pe=$true},
  @{Name='Phone Kit SDK';Path='scripts\phone_kit\sdk\phone-kit.js';Pe=$false},
  @{Name='Phone Kit plugin';Path='plugins\phone-kit.asi';Pe=$true},
  @{Name='Phone Kit runtime';Path='scripts\phone_kit_runtime.luau';Pe=$false}
 )
 foreach($dep in $spec){
  $file=Join-Path $folder $dep.Path
  $present=Test-Path -LiteralPath $file -PathType Leaf
  $good=$false;$detail='Missing';$version=''
  if($present){
   $item=Get-Item -LiteralPath $file
   if($dep.Pe){
    $good=Test-PeX64 $file
    if($good){$detail='x64 PE detected';$version=[string]$item.VersionInfo.FileVersion}
    else{$detail='Invalid / unreadable x64 PE'}
   } else{
    $good=$item.Length -gt 0
    $detail=if($good){'File detected'}else{'Empty file'}
   }
  }
  [pscustomobject]@{Name=$dep.Name;Path=$dep.Path;OK=$good;Detail=$detail;Version=$version}
 }
}
# The three requirements, each with its missing or damaged files.
function Get-ViseVersion([string]$folder) {
 try{return [string](Get-Content -LiteralPath (Join-Path $folder 'vise-bundle.json') -Raw -ErrorAction Stop | ConvertFrom-Json).version}catch{return ''}
}
function Get-Groups([string]$folder=$Runner) {
 $rows=@(Get-DependencyReport $folder)
 foreach($g in @(@{Name='VODKA';Url=''},@{Name='VISE';Url=$ViseUrl},@{Name='Phone Kit';Url=$PhoneKitUrl})){
  $members=@($rows | Where-Object {$_.Name.StartsWith($g.Name+' ')})
  $wrong=@($members | Where-Object {!$_.OK})
  $detail=''
  if($g.Name -eq 'VODKA'){$detail=Shorten $folder 40}
  if($g.Name -eq 'VISE'){$detail=Get-ViseVersion $folder}
  [pscustomobject]@{Name=$g.Name;Url=$g.Url;OK=($members.Count -gt 0 -and $wrong.Count -eq 0);Wrong=$wrong;Detail=$detail}
 }
}
function Show-Groups([object[]]$groups) {
 foreach($g in $groups){
  if($g.OK){Show-Status 'ok' $g.Name $g.Detail}
  else{Show-Status 'missing' $g.Name (T 'needed to run CIA Services' 'nécessaire à CIA Services')}
 }
}
function Show-MissingFiles([object[]]$groups) {
 foreach($g in @($groups | Where-Object {!$_.OK})){
  Write-Host '';Say ($g.Name+(T ':' ' :')) 'Yellow'
  foreach($file in $g.Wrong){
   $why=if($file.Detail -eq 'Missing'){T 'not found' 'introuvable'}else{T 'damaged or incomplete' 'endommagé ou incomplet'}
   Say ('   '+$file.Path.PadRight(40)+$why)
  }
 }
}
function Show-FileDetails {
 foreach($row in @(Get-DependencyReport)){
  $color=if($row.OK){'Gray'}else{'Yellow'}
  Say (('   '+$row.Path).PadRight(44)+$row.Detail+$(if($row.Version){"  $($row.Version)"})) $color
 }
}
# Install only the two reviewed Windows packages. Do not fetch a mutable "latest".
function Get-Packages {
 $lock=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'dependency-lock.json') -Raw -Encoding UTF8 | ConvertFrom-Json
 @(
  @{Name='VISE';Version='0.9.9';File='VISE-Runner-Bundle-0.9.9-windows-x64.zip';Base='https://github.com/letilav0/VISE/releases/download/v0.9.9/';Marker='Install-VISE.cmd';Files=$lock.VISE},
  @{Name='Phone Kit';Version='0.3.0';File='dazacode.phone-kit-0.3.0.zip';Base='https://github.com/dazacode/phone-kit/releases/download/v0.3.0/';Marker='mod.json';Files=$lock.'Phone Kit'}
 )
}
function Get-PackageArchive($pkg,[string]$work) {
 $file=Join-Path $Root $pkg.File
 if(Test-Path -LiteralPath $file -PathType Leaf){return $file}
 $file=Join-Path $work $pkg.File
 $ProgressPreference='SilentlyContinue'
 $old=[Net.ServicePointManager]::SecurityProtocol
 try {
  [Net.ServicePointManager]::SecurityProtocol=$old -bor [Net.SecurityProtocolType]::Tls12
  Invoke-WebRequest -UseBasicParsing -Uri ($pkg.Base+$pkg.File) -OutFile $file -TimeoutSec 120 -MaximumRedirection 5 -ErrorAction Stop
 } finally {[Net.ServicePointManager]::SecurityProtocol=$old}
 return $file
}
function Expand-CheckedPackage($pkg,[string]$file,[string]$dest) {
 Add-Type -AssemblyName System.IO.Compression.FileSystem
 if((Get-Item -LiteralPath $file).Length -gt 64MB){throw 'ZIP too large'}
 $zip=[IO.Compression.ZipFile]::OpenRead($file)
 try {
  # Only lockfile paths can reach disk. Never use an archive path as a destination.
  $markers=@($zip.Entries | Where-Object {$_.Name -eq $pkg.Marker})
  if($markers.Count -ne 1){throw "Unexpected archive layout: $file"}
  $rootName=$markers[0].FullName
  $prefix=$rootName.Substring(0,$rootName.Length-$pkg.Marker.Length)
  $index=@{}
  foreach($entry in $zip.Entries){
   if(!$entry.Name){continue}
   if($index.ContainsKey($entry.FullName)){throw 'Duplicate ZIP entry'}
   $index[$entry.FullName]=$entry
  }
  $total=0
  foreach($prop in $pkg.Files.PSObject.Properties){
   $rel=$prop.Name
   if($rel -notmatch '^[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)*$' -or $rel.Contains('..')){throw "Invalid package path: $rel"}
   $entry=$index[$prefix+$rel]
   if(!$entry){throw "Missing package file: $rel"}
   $total+=$entry.Length
   if($total -gt 128MB){throw 'Unpacked files too large'}
   $dst=Join-Path $dest $rel
   New-Parent $dst
   [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$dst,$false)
   if((Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash -ne $prop.Value){throw "SHA-256 mismatch: $rel"}
  }
 } finally {$zip.Dispose()}
}
function Test-PackageTarget($pkg) {
 if($pkg.Name -eq 'VISE'){
  # Do not replace an unknown loader or repair a different VISE version in place.
  foreach($rel in @('vise_core.dll','vise-bundle.json','.vise-install-manifest.json','plugins/vise-luau.asi','plugins/vise-menu.asi','xinput1_4.dll','ViceHook.dll')){
   if(Test-Path -LiteralPath (Join-Path $Runner $rel)){return $false}
  }
  if($Runner -match '[%!"&|<>^]'){return $false}
  foreach($rel in @('plugins','scripts','mods','profiles','tools','scripts/lib')){Assert-PlainPath (Join-Path $Runner $rel)}
 }else{
  if(Test-Path -LiteralPath (Join-Path $Runner 'mods/dazacode.phone-kit')){return $false}
  foreach($prop in $pkg.Files.PSObject.Properties){
   if($prop.Name -notmatch '^(plugins|scripts)/'){continue}
   $dst=Join-Path $Runner $prop.Name
   Assert-PlainPath $dst
   if((Test-Path -LiteralPath $dst) -and (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash -ne $prop.Value){return $false}
  }
 }
 return $true
}
function Install-PhoneFiles($pkg,[string]$source) {
 $added=New-Object 'System.Collections.Generic.List[string]'
 try {
  foreach($prop in $pkg.Files.PSObject.Properties){
   if($prop.Name -notmatch '^(plugins|scripts)/'){continue}
   $dst=Join-Path $Runner $prop.Name
   Assert-PlainPath $dst
   if(!(Test-Path -LiteralPath $dst)){
    New-Parent $dst
    [IO.File]::Copy((Join-Path $source $prop.Name),$dst,$false)
    $added.Add($dst)
   }
   if((Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash -ne $prop.Value){throw "Phone Kit: $dst"}
  }
  if(@(Get-Groups | Where-Object {$_.Name -eq 'Phone Kit' -and !$_.OK}).Count){throw 'Phone Kit verification failed'}
 } catch {
  foreach($path in $added){Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue}
  throw
 }
}
function Install-Requirements($packages) {
 $work=Join-Path ([IO.Path]::GetTempPath()) ('cia-'+[guid]::NewGuid().ToString('N'))
 [void](New-Item -ItemType Directory -Path $work)
 try {
  foreach($pkg in $packages){
   Say ((T 'Preparing ' 'Préparation de ')+$pkg.Name+' '+$pkg.Version+' ...') 'Cyan'
   $file=Get-PackageArchive $pkg $work
   Expand-CheckedPackage $pkg $file (Join-Path $work $pkg.Name)
  }
  foreach($pkg in $packages){
   Ensure-Closed
   if(!(Test-PackageTarget $pkg)){throw (T 'Existing files detected. Check the folder again.' 'Fichiers existants détectés. Vérifiez le dossier.')}
   $src=Join-Path $work $pkg.Name
   if($pkg.Name -eq 'VISE'){
    $cmd=Join-Path $src 'Install-VISE.cmd'
    if($cmd -match '[%!"&|<>^]'){throw 'Use the manual VISE installer for this temporary path.'}
    Push-Location -LiteralPath $src
    try {
     & $cmd /install $Runner --no-trainer | Out-Host
     if($LASTEXITCODE -ne 0){throw "Install-VISE.cmd: $LASTEXITCODE"}
    } finally {Pop-Location}
   }else{Install-PhoneFiles $pkg $src}
   if(@(Get-Groups | Where-Object {$_.Name -eq $pkg.Name -and !$_.OK}).Count){throw ($pkg.Name+' verification failed')}
   Show-Status 'ok' $pkg.Name $pkg.Version
  }
 } finally {Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue}
}
function Ensure-Dependencies {
 while($true){
  $groups=@(Get-Groups)
  $missing=@($groups | Where-Object {!$_.OK})
  if(!$missing.Count){return $true}
  if($missing.Name -contains 'VODKA'){
   Show-MissingFiles $missing
   throw (T 'Select the VODKA folder containing a valid vodka.exe.' 'Choisissez le dossier VODKA contenant un fichier vodka.exe valide.')
  }
  Show-Groups $groups
  $plan=@()
  foreach($pkg in (Get-Packages)){
   if($missing.Name -notcontains $pkg.Name){continue}
   if(Test-PackageTarget $pkg){$plan+=$pkg}
   else{Say ($pkg.Name+(T ' needs manual repair. Existing files will be kept.' ' nécessite une réparation manuelle. Fichiers conservés.')) 'Yellow'}
  }
  if($plan.Count -eq $missing.Count){
   Say (T 'Use local ZIPs next to INSTALL.cmd or download from GitHub:' 'ZIP à côté de INSTALL.cmd ou téléchargement sur GitHub :') 'White'
   foreach($pkg in $plan){Say ($pkg.Name+' '+$pkg.Version+'   '+$pkg.Base.Split('/')[3]) 'Cyan'}
   if($missing.Name -contains 'VISE'){Say (T 'VISE will be installed without the optional trainer.' 'VISE sera installé sans le menu de triche facultatif.')}
   if(Confirm-Step (T 'Download if needed and install these components?' 'Télécharger si nécessaire et installer ces composants ?')){
    try{Install-Requirements $plan}
    catch{Say $_.Exception.Message 'Red'}
   }
  }
  $missing=@(Get-Groups | Where-Object {!$_.OK})
  if(!$missing.Count){return $true}
  Show-MissingFiles $missing
  $choice=Select-Menu @(
   @{Id='back';Key='0';Text=(T 'Back' 'Retour')},
   @{Id='retry';Key='R';Text=(T 'Check again' 'Vérifier à nouveau')},
   @{Id='links';Key='G';Text=(T 'Open official download pages' 'Ouvrir les pages officielles')})
  if($choice -eq 'back'){return $false}
  if($choice -eq 'links'){foreach($g in $missing){if($g.Url){Open-Page $g.Url}};return $false}
 }
}
function Test-Newer([string]$candidate,[string]$base) {
 if(!$candidate){return $false}
 if(!$base){return $true}
 $pattern='^(\d{1,8}\.\d{1,8}\.\d{1,8})(?:-rc(\d{1,8}))?$'
 if($candidate -notmatch $pattern){throw 'Invalid package version'}
 $left=[version]$Matches[1];$lrc=if($Matches[2]){[int]$Matches[2]}else{[int]::MaxValue}
 if($base -notmatch $pattern){throw 'Invalid installed version'}
 $right=[version]$Matches[1];$rrc=if($Matches[2]){[int]$Matches[2]}else{[int]::MaxValue}
 return ($left -gt $right -or ($left -eq $right -and $lrc -gt $rrc))
}
function Get-CiaRelease($reply) {
 if($reply.draft -or $reply.prerelease -or $reply.tag_name -cnotmatch '^v(\d{1,8}\.\d{1,8}\.\d{1,8})$'){return}
 $v=$Matches[1]
 $name="CIA-Services-$v.zip"
 $url="https://github.com/Donutake/cia-services/releases/download/v$v/$name"
 $items=@($reply.assets | Where-Object {$_.name -ceq $name -and $_.browser_download_url -ceq $url})
 $hash='';$size=0
 if($items.Count -eq 1){
  $size=[long]$items[0].size
  if($size -gt 0 -and $size -le 32MB -and $items[0].digest -match '^sha256:([a-f0-9]{64})$'){$hash=$Matches[1]}
 }
 $notes=([string]$reply.body -replace '[\p{Cc}\p{Cf}]',' ' -replace '\s+',' ').Trim()
 return [pscustomobject]@{Version=$v;Url=$url;Hash=$hash;Size=$size;Notes=$notes}
}
function Request-CiaRelease {
 $ProgressPreference='SilentlyContinue'
 $old=[Net.ServicePointManager]::SecurityProtocol
 try {
  [Net.ServicePointManager]::SecurityProtocol=$old -bor [Net.SecurityProtocolType]::Tls12
  $answer=Invoke-RestMethod -Uri 'https://api.github.com/repos/Donutake/cia-services/releases/latest' -TimeoutSec 5 -UserAgent "CIA-Services-Setup/$Version" -ErrorAction Stop
  Get-CiaRelease $answer
 }catch{return}
 finally{[Net.ServicePointManager]::SecurityProtocol=$old}
}
function Expand-CiaUpdate($info,[string]$file,[string]$dest){
 if(!$info.Hash -or (Get-Item -LiteralPath $file).Length -ne $info.Size -or (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $info.Hash){throw 'GitHub ZIP: SHA-256 / size mismatch'}
 Add-Type -AssemblyName System.IO.Compression.FileSystem
 $zip=[IO.Compression.ZipFile]::OpenRead($file)
 try{
  # Never run downloaded setup code. Extract only the manifest and known mod locations.
  $total=0
  foreach($e in $zip.Entries){
   if(!$e.Name){continue}
   if($e.FullName -ceq 'CIA Services/support/manifest.json'){$path='manifest.json'}
   elseif($e.FullName -cmatch '^CIA Services/payload/(scripts/(?:[a-zA-Z0-9_-]+/)*[a-zA-Z0-9_-]+\.(?:luau|png|jpg|html|js|css|json))$'){
    $path='payload/'+$Matches[1]
   }elseif($e.FullName.StartsWith('CIA Services/payload/')){throw 'Incompatible archive layout'}
   else{continue}
   $total+=$e.Length
   if($total -gt 64MB){throw 'Archive too large'}
   $dst=Join-Path $dest $path
   New-Parent $dst
   [IO.Compression.ZipFileExtensions]::ExtractToFile($e,$dst,$false)
  }
 }finally{$zip.Dispose()}
}
function Install-CiaUpdate($info){
 $current=Get-InstallState
 if($current.Name -eq 'paused' -or !(Test-Newer $info.Version $Version) -or !(Test-Newer $info.Version $current.Release)){return}
 Show-Header ('GitHub   '+$info.Version)
 if($info.Notes){Say (Shorten $info.Notes 420)}
 if(!$info.Hash){
  Say (T 'No verified ZIP. Open the official release to update manually.' 'ZIP non vérifiable. Consultez la version officielle.') 'Yellow'
  if(Confirm-Step (T 'Open GitHub?' 'Ouvrir GitHub ?')){Open-Page ('https://github.com/Donutake/cia-services/releases/tag/v'+$info.Version)}
  return
 }
 Ensure-Closed
 Assert-PlainPath $State
 Say $Runner 'Cyan'
 if(!(Confirm-Step (T 'Download and install this release?' 'Télécharger et installer cette version ?'))){return}
 $work=Join-Path ([IO.Path]::GetTempPath()) ('cia-update-'+[guid]::NewGuid().ToString('N'))
 [void](New-Item -ItemType Directory -Path $work)
 $old=[Net.ServicePointManager]::SecurityProtocol
 try{
  $file=Join-Path $work 'release.zip'
  [Net.ServicePointManager]::SecurityProtocol=$old -bor [Net.SecurityProtocolType]::Tls12
  Invoke-WebRequest -UseBasicParsing -Uri $info.Url -OutFile $file -TimeoutSec 90 -ErrorAction Stop
  Expand-CiaUpdate $info $file $work
  # Scope these variables to this install only.
  $Version=$info.Version
  $Payload=Join-Path $work 'payload'
  $m=Read-Manifest (Join-Path $work 'manifest.json')
  $main=Get-Content -LiteralPath (Join-Path $Payload 'scripts/cia_services.luau') -Raw
  if(!$main.Contains(('local RELEASE="'+$Version+'"'))){throw 'Inconsistent release'}
  if(!(Ensure-Dependencies)){return}
  Ensure-Closed
  if(!(Test-Newer $Version (Get-InstallState).Release)){return}
  Install-CiaServices $current.MapOff $m
 }finally{
  [Net.ServicePointManager]::SecurityProtocol=$old
  Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
 }
}
function Get-InstallState {
 $live=@($Owned | Where-Object {Test-Path -LiteralPath (Join-Path $Runner $_)})
 $release='';$mode=''
 try{
  $m=Get-Content -LiteralPath (Join-Path $State 'installed.json') -Raw -ErrorAction Stop | ConvertFrom-Json
  $release=[string]$m.release;$mode=[string]$m.mapMode
 }catch{}
 $detail=$release;if($mode -eq 'off'){$detail+=T ' (map pins off)' ' (repères désactivés)'}
 $name='off'
 if(Test-Path -LiteralPath (Join-Path $State 'suspended') -PathType Container){$name=if($live.Count){'bad'}else{'paused'}}
 elseif($live.Count -eq $Owned.Count){$name=if($release -and (Test-Newer $Version $release)){'update'}else{'ok'};if($name -eq 'update'){$detail="$release  >  $Version"}}
 elseif($live.Count){$name='bad';$detail=T 'incomplete, install again' 'incomplet, réinstallez'}
 [pscustomobject]@{Name=$name;Detail=$detail;Release=$release;MapOff=($mode -eq 'off')}
}
function Test-InstalledFiles {
 $record=Join-Path $State 'installed.json'
 if(!(Test-Path -LiteralPath $record -PathType Leaf)){Say (T 'CIA Services is not installed here.' 'CIA Services n''est pas installé ici.');return}
 try{
  $m=Get-Content -LiteralPath $record -Raw | ConvertFrom-Json
  $base=$Runner
  if(Test-Path -LiteralPath (Join-Path $State 'suspended') -PathType Container){$base=Join-Path $State 'suspended'}
  $bad=0;$count=0
  foreach($f in $m.files){
   $rel=([string]$f.path).Replace('/','\')
   # Only read the exact CIA paths. Never follow arbitrary paths in a manifest.
   $allowed=$false
   if(![IO.Path]::IsPathRooted($rel) -and !$rel.Contains('..')){
    foreach($o in $Owned){if($rel -eq $o -or $rel.StartsWith($o+'\',[StringComparison]::OrdinalIgnoreCase)){$allowed=$true;break}}
   }
   if(!$allowed){$bad++;continue}
   $dst=Join-Path $base $rel;$count++
   try{if(!(Test-Path -LiteralPath $dst -PathType Leaf) -or (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash -ne $f.sha256){$bad++}}catch{$bad++}
  }
  if($count -gt 0 -and $bad -eq 0){Say ("$count "+(T 'files verified (SHA-256)' 'fichiers vérifiés (SHA-256)')) 'Green'}
  else{Say ("$bad "+(T 'file(s) missing or changed. Install again to repair.' 'fichier(s) manquant(s) ou modifié(s). Réinstallez pour réparer.')) 'Yellow'}
 }catch{Say (T 'Installation record unreadable.' 'Fiche d''installation illisible.') 'Yellow'}
}
function Save-Json($obj,[string]$path) {
 $tmp=$path+'.tmp'
 ConvertTo-Json -InputObject $obj -Depth 10 | Set-Content -LiteralPath $tmp -Encoding UTF8
 Move-Item -LiteralPath $tmp -Destination $path -Force
}
function Install-CiaServices([bool]$mapOff=$false,$manifest=$null) {
 if(Test-Path -LiteralPath (Join-Path $State 'suspended')){throw (T 'CIA Services is suspended. Resume it before installing an update.' 'CIA Services est suspendu. Réactivez-le avant la mise à jour.')}
 if(!$manifest){$manifest=Read-Manifest}
 $profileRel='scripts\lib\cia_services_map_profile.luau'
 $offSource=Join-Path $PSScriptRoot 'map-off.luau'
 if($mapOff){
  if(!(Test-Path -LiteralPath $offSource -PathType Leaf) -or
     (Get-FileHash -LiteralPath $offSource -Algorithm SHA256).Hash -ne $manifest.mapOff.sha256){throw 'Diagnostic profile damaged.'}
  $profile=@($manifest.files | Where-Object {([string]$_.path).Replace('/','\') -eq $profileRel})
  if($profile.Count -ne 1){throw 'Missing map profile in manifest.'}
  $profile[0].sha256=$manifest.mapOff.sha256
  $profile[0].bytes=$manifest.mapOff.bytes
 }
 $id=(Get-Date -Format 'yyyyMMdd-HHmmss-fff')
 $stage=Join-Path $State "stage-$id"
 $bak=Join-Path $State "backups\$id"
 $moved=New-Object 'System.Collections.Generic.List[string]'
 $created=New-Object 'System.Collections.Generic.List[string]'
 foreach ($rel in @(($Owned+$Legacy) | Select-Object -Unique)) {Assert-PlainPath (Join-Path $Runner $rel)}
 Write-Host '';Say (T '1/3  Checking the archive' '1/3  Vérification de l''archive') 'Cyan'
 [void](New-Item -ItemType Directory -Path $stage,$bak -Force)
 try {
  foreach ($f in $manifest.files) {
   $rel=([string]$f.path).Replace('/','\')
   $dst=Join-Path $stage $rel
   New-Parent $dst
   $src=Join-Path $Payload $rel
   if($mapOff -and $rel -eq $profileRel){$src=$offSource}
   [IO.File]::Copy($src,$dst,$false)
   if ((Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash -ne $f.sha256) {throw "Invalid copy : $rel"}
  }
  Say (T '2/3  Backing up and installing' '2/3  Sauvegarde et installation') 'Cyan'
  # The entire old app directory is preserved, including custom pictures.
  foreach ($rel in @(($Owned+$Legacy) | Select-Object -Unique)) {
   $old=Join-Path $Runner $rel
   if (Test-Path -LiteralPath $old) {
    $backup=Join-Path $bak $rel
    New-Parent $backup
    Move-Item -LiteralPath $old -Destination $backup
    $moved.Add($rel)
   }
  }
  foreach ($rel in $Owned) {
   $dst=Join-Path $Runner $rel
   New-Parent $dst
   Move-Item -LiteralPath (Join-Path $stage $rel) -Destination $dst
   $created.Add($rel)
  }
  Say (T '3/3  Checking the installed files' '3/3  Contrôle des fichiers installés') 'Cyan'
  foreach ($f in $manifest.files) {
   $dst=Join-Path $Runner (([string]$f.path).Replace('/','\'))
   if ((Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash -ne $f.sha256) {throw "Final verification failed : $dst"}
  }
  Save-Json @{release=$Version;installed=$Owned;backup=$bak;files=$manifest.files;mapMode=$(if($mapOff){'off'}else{'logo'})} (Join-Path $State 'installed.json')
 } catch {
  $failure=$_
  # Only paths moved into place by this transaction are removed.
  for ($i=$created.Count-1;$i -ge 0;$i--) {
   $dst=Join-Path $Runner $created[$i]
   if (Test-Path -LiteralPath $dst) {Remove-Item -LiteralPath $dst -Recurse -Force}
  }
  for ($i=$moved.Count-1;$i -ge 0;$i--) {
   $rel=$moved[$i];$dst=Join-Path $Runner $rel;New-Parent $dst
   Move-Item -LiteralPath (Join-Path $bak $rel) -Destination $dst
  }
  throw $failure
 } finally {
  if (Test-Path -LiteralPath $stage) {Remove-Item -LiteralPath $stage -Recurse -Force}
 }
 Show-Box @(((T 'CIA Services is installed: ' 'CIA Services est installé : ')+$Version),
  (T 'Start the game and open CIA Services on the phone.' 'Lancez le jeu et ouvrez CIA Services sur le téléphone.'),'',
  (T 'Do not teleport with a mod menu during a rental: it breaks deliveries.' 'Ne vous téléportez pas avec un mod menu : cela bloque la livraison.')) 'Green'
 if($mapOff){Say (T 'Map pins are off (diagnostic). Install normally to get them back.' 'Repères désactivés (diagnostic). Réinstallez pour les rétablir.') 'Yellow'}
 if($moved.Count){Say ((T 'Backup: ' 'Sauvegarde : ')+$bak) 'DarkGray'}
}
function Uninstall-CiaServices {
 $installed=Join-Path $State 'installed.json'
 if (!(Test-Path -LiteralPath $installed)) {throw (T 'CIA Services is not installed here. No files changed.' 'CIA Services n''est pas installé ici. Aucun fichier modifié.')}
 $record=Get-Content -LiteralPath $installed -Raw | ConvertFrom-Json
 if ($record.release -notmatch '^1\.\d+\.\d+(?:-rc\d+)?$') {throw 'Unrecognized managed version. No files changed.'}
 if(Test-Path -LiteralPath (Join-Path $State 'suspended')){throw (T 'Resume CIA Services before uninstalling.' 'Réactivez CIA Services avant de le désinstaller.')}
 $bak=Join-Path $State ('uninstalled\'+(Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
 $moved=New-Object 'System.Collections.Generic.List[string]'
 try {
  foreach ($rel in $Owned) {
   $src=Join-Path $Runner $rel;Assert-PlainPath $src
   if (Test-Path -LiteralPath $src) {
    $dst=Join-Path $bak $rel;New-Parent $dst
    Move-Item -LiteralPath $src -Destination $dst;$moved.Add($rel)
   }
  }
  New-Parent (Join-Path $bak 'installed.json')
  Move-Item -LiteralPath $installed -Destination (Join-Path $bak 'installed.json')
 } catch {
  for ($i=$moved.Count-1;$i -ge 0;$i--) {
   $rel=$moved[$i];$dst=Join-Path $Runner $rel;New-Parent $dst
   Move-Item -LiteralPath (Join-Path $bak $rel) -Destination $dst
  }
  throw
 }
 Write-Host '';Say (T 'CIA Services has been removed.' 'CIA Services a été retiré.') 'Green'
 Say ((T 'Backup: ' 'Sauvegarde : ')+$bak) 'DarkGray'
}
# Temporarily relocate the mod outside scripts/ and plugins/. No change to
# VISE, Phone Kit, other mods, saves or the rental journal. Exact reverse moves.
function Test-EmptyHold([string]$hold){
 if(!(Test-Path -LiteralPath $hold -PathType Container)){return $false}
 foreach($entry in @(Get-ChildItem -LiteralPath $hold -Recurse -Force)){
  if(!$entry.PSIsContainer -or ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint)){return $false}
 }
 return $true
}
function Set-Suspension([bool]$suspend) {
 $hold=Join-Path $State 'suspended'
 Assert-PlainPath $hold
 if($suspend){
  if(Test-Path -LiteralPath $hold){throw 'CIA Services is already suspended or a previous suspension is incomplete.'}
  if(!(Test-Path -LiteralPath (Join-Path $Runner $Owned[0]) -PathType Leaf)){
   throw 'CIA Services service file not found. No files changed.'
  }
  $from=$Runner;$to=$hold
 }else{
  if(!(Test-Path -LiteralPath $hold -PathType Container)){throw 'No suspended CIA Services installation found.'}
  if(!(Test-Path -LiteralPath (Join-Path $hold $Owned[0]) -PathType Leaf)){throw 'Suspended service missing. Check the backup manually.'}
  $from=$hold;$to=$Runner
 }
 foreach($rel in $Owned){
  $src=Join-Path $from $rel;$dst=Join-Path $to $rel
  Assert-PlainPath $src;Assert-PlainPath $dst
  if(Test-Path -LiteralPath $dst){throw "Destination already exists: $dst. No files changed."}
 }
 $moved=New-Object 'System.Collections.Generic.List[string]'
 try{
  foreach($rel in $Owned){
   $src=Join-Path $from $rel
   if(Test-Path -LiteralPath $src){
    $dst=Join-Path $to $rel;New-Parent $dst
    Move-Item -LiteralPath $src -Destination $dst;$moved.Add($rel)
   }
  }
 }catch{
  $failure=$_
  for($i=$moved.Count-1;$i -ge 0;$i--){
   $rel=$moved[$i];$dst=Join-Path $from $rel;New-Parent $dst
   Move-Item -LiteralPath (Join-Path $to $rel) -Destination $dst
  }
  # Remove only empty directories created by this suspension.
  if($suspend -and (Test-EmptyHold $hold)){
   Remove-Item -LiteralPath $hold -Recurse -Force
  }
  throw $failure
 }
 if($suspend){
  Write-Host '';Say (T 'CIA Services is suspended. Play as usual to see if the crash still happens.' 'CIA Services est suspendu. Jouez pour voir si le crash se reproduit.') 'Green'
 }else{
  # Only empty directories remain; preserve any unexpected files.
  if(Test-EmptyHold $hold){
   Remove-Item -LiteralPath $hold -Recurse -Force
  }else{Write-Host "  Additional files remain in $hold. They were not removed." -ForegroundColor Yellow}
  Write-Host '';Say (T 'CIA Services is active again.' 'CIA Services est de nouveau actif.') 'Green'
 }
}
function Get-LauncherLogs {
 @(Get-ChildItem -LiteralPath $Runner -File -Filter 'RTXMFG-vodka-*.log' -ErrorAction SilentlyContinue |
  Where-Object {($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0} |
  Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 3)
}
function Read-ReportTail([string]$path,[int]$lines) {
 try{
  if(!(Test-Path -LiteralPath $path -PathType Leaf)){return}
  Assert-PlainPath $path
  Get-Content -LiteralPath $path -Tail $lines -ErrorAction Stop
 }catch{Write-Host "  An optional log could not be read." -ForegroundColor DarkYellow}
}
function Protect-ReportLine([string]$line) {
 # Best-effort redaction; the report opens for player review before sharing.
 foreach($pair in @(
  @{Value=$Runner;Replacement='[VODKA]'},
  @{Value=$env:USERPROFILE;Replacement='[USERPROFILE]'},
  @{Value=$env:LOCALAPPDATA;Replacement='[LOCALAPPDATA]'},
  @{Value=$env:APPDATA;Replacement='[APPDATA]'},
  @{Value=$env:COMPUTERNAME;Replacement='[COMPUTER]'}
  )){
  if(![string]::IsNullOrWhiteSpace($pair.Value)){
   $line=[regex]::Replace($line,[regex]::Escape($pair.Value),$pair.Replacement,[Text.RegularExpressions.RegexOptions]::IgnoreCase)
  }
 }
 $line=[regex]::Replace($line,'(?i)[a-z]:[\\/]+Users[\\/]+[^\\/\r\n"<>|]+','[USERPROFILE]')
 $line=[regex]::Replace($line,'(?i)\\\\[^\\\s]+\\[^\\\s]+','[NETWORK-PATH]')
 $line=[regex]::Replace($line,'(?i)\bhttps?://\S+','[URL]')
 $line=[regex]::Replace($line,'(?i)\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b','[EMAIL]')
 $line=[regex]::Replace($line,'(?i)\b(?:ip(?: address)?|remote address|endpoint)\s*[:=]\s*(?:\d{1,3}\.){3}\d{1,3}','[NETWORK ADDRESS]')
 $line=[regex]::Replace($line,'(?i)\bBearer\s+[^\s,;]+','[REDACTED CREDENTIAL]')
 $line=[regex]::Replace($line,'(?i)\b(?:authorization|password|token|api[-_ ]?key|secret|session[-_ ]?id)\s*(?:[:=]\s*|\s+)["'']?[^\s,;"'']+','[REDACTED CREDENTIAL]')
 if($env:USERNAME -and $env:USERNAME.Length -ge 3){
  $line=[regex]::Replace($line,'(?i)(?<![A-Z0-9_])'+[regex]::Escape($env:USERNAME)+'(?![A-Z0-9_])','[USER]')
 }
 if($line.Length -gt 1500){$line=$line.Substring(0,1500)+' [TRUNCATED]'}
 return $line
}
# Writes the report and returns its path. Bounded excerpts of known logs only.
function New-CrashReport([string[]]$evidence,[string]$description) {
 [void](New-Item -ItemType Directory -Path $ReportDir -Force)
 $stamp=Get-Date -Format 'yyyyMMdd-HHmmss-fff'
 $dest=Join-Path $ReportDir "CIA-Services-Crash-$stamp.txt"
 $report=@("CIA Services | crash / problem report | format 2","Generated UTC: $([DateTime]::UtcNow.ToString('o'))","Setup version: $Version")
 if($description){$report+=("Player description: "+$description)}
 $report+='--- Signs of a crash ---'
 $report+=$(if($evidence.Count){$evidence}else{'No game crash recorded by Windows in the last two hours; report made by the player.'})
 $record=Join-Path $State 'installed.json'
 if(Test-Path -LiteralPath $record -PathType Leaf){
  try{
   Assert-PlainPath $record
   $managed=Get-Content -LiteralPath $record -Raw | ConvertFrom-Json
   $report+=("Installed release: "+$managed.release)
   $report+=("Map profile: "+$managed.mapMode)
  }catch{$report+='Installed release: unknown (unreadable record)'}
 }else{$report+='Installed release: no managed record'}
 $report+=("Suspended: "+(Test-Path -LiteralPath (Join-Path $State 'suspended') -PathType Container))
 $svc=Join-Path $Runner 'scripts\cia_services.luau'
 if(Test-Path -LiteralPath $svc -PathType Leaf){
  try{
   Assert-PlainPath $svc
   $report+=("Service SHA256: "+(Get-FileHash -LiteralPath $svc -Algorithm SHA256).Hash)
   $report+=@(Get-Content -LiteralPath $svc -TotalCount 20 | Select-String 'local RELEASE=' | ForEach-Object {$_.Line})
  }catch{$report+='Service hash unavailable'}
 }else{$report+='Active service: absent'}
 $report+='--- System (no serial numbers) ---'
 $report+=("OS: "+[Environment]::OSVersion.VersionString+" | x64 OS: "+[Environment]::Is64BitOperatingSystem)
 try{
  $mem=Get-CimInstance Win32_ComputerSystem -Property TotalPhysicalMemory -OperationTimeoutSec 3 -ErrorAction Stop
  if($mem.TotalPhysicalMemory){$report+=("RAM: {0:N1} GiB" -f ($mem.TotalPhysicalMemory/1GB))}
 }catch{$report+='RAM: unavailable'}
 try{
  $gpus=@(Get-CimInstance Win32_VideoController -Property Name,DriverVersion -OperationTimeoutSec 3 -ErrorAction Stop | Select-Object -First 4)
  foreach($gpu in $gpus){$report+=("GPU: "+$gpu.Name+" | driver: "+$gpu.DriverVersion)}
 }catch{$report+='GPU: unavailable'}
 $report+='--- Requirements ---'
 try{
  foreach($row in @(Get-DependencyReport)){
   $report+=("$($row.Name) | $($row.Detail) | $($row.Version)")
  }
 }catch{$report+='Requirements inspection incomplete'}
 $bundle=Join-Path $Runner 'vise-bundle.json'
 if(Test-Path -LiteralPath $bundle -PathType Leaf){
  try{Assert-PlainPath $bundle;$meta=Get-Content -LiteralPath $bundle -Raw | ConvertFrom-Json;$report+=("VISE bundle: "+$meta.version)}catch{}
 }
 $report+='--- Installed plugin filenames (not file contents) ---'
 $pluginDir=Join-Path $Runner 'plugins'
 if(Test-Path -LiteralPath $pluginDir -PathType Container){
  try{Assert-PlainPath $pluginDir;$report+=@(Get-ChildItem -LiteralPath $pluginDir -File -Filter '*.asi' -ErrorAction Stop | Select-Object -First 80 -ExpandProperty Name)}catch{$report+='Plugin list unavailable'}
 }
 $report+='--- Windows: game crashes, last 48 h (module and offset only) ---'
 $events=@(Get-CrashEvents (Get-Date).AddDays(-2))
 $report+=$(if($events.Count){$events}else{'No game crash recorded by Windows in the last 48 hours.'})
 $report+='--- Newest crash log in the VODKA folder (last 80 lines) ---'
 $crashLog=@(Get-CrashLogs | Where-Object {$_.LastWriteTimeUtc -ge [DateTime]::UtcNow.AddDays(-2)} | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1)
 if($crashLog.Count){$report+=($crashLog[0].Name+' | UTC '+$crashLog[0].LastWriteTimeUtc.ToString('o'));$report+=@(Read-ReportTail $crashLog[0].FullName 80)}else{$report+='None in the last 48 hours.'}
 $report+='--- VISE: CIA activity and script errors (last 240 matching lines) ---'
 $vise=Join-Path $Runner 'vise.log'
 $viseTime=$null
 if(Test-Path -LiteralPath $vise -PathType Leaf){
  $viseTime=(Get-Item -LiteralPath $vise).LastWriteTimeUtc
  $report+=("Log UTC write time: "+(Get-Item -LiteralPath $vise).LastWriteTimeUtc.ToString('o'))
  $report+=@(Read-ReportTail $vise 20000 | Select-String 'CIA_SERVICES|CIA (?:RC[0-9]+|[0-9]+\.[0-9]+\.[0-9]+)|LEONIDA_SPECIAL|Luau reload rejected|require\(\) package modules|\[ERROR\]|\[phone-kit\]|faulted|Luau heap' | Select-Object -Last 240 | ForEach-Object {$_.Line})
 }else{$report+='vise.log not found'}
 $report+='--- VODKA: recent launcher crash / performance lines ---'
 $logs=@(Get-LauncherLogs)
 if($logs.Count -eq 0){$report+='No matching RTX MFG VODKA launcher logs found.'}
 $crashPattern='(?i)\[launcher\]|\bcrash\b|\bexception\b|0xc0000005|\bfatal\b|hitch:|\b(error|failed)\b'
 $i=0
 foreach($file in $logs){
  $i++
  $old=if($viseTime -and $file.LastWriteTimeUtc -lt $viseTime.AddMinutes(-30)){' | STALE: older than the last VISE session'}else{''}
  $report+=("Launcher log #$i | last modified UTC: "+$file.LastWriteTimeUtc.ToString('o')+$old)
  if($old){continue}
  $hits=@(Read-ReportTail $file.FullName 2200 | Select-String $crashPattern | Select-Object -Last 140 | ForEach-Object {$_.Line})
  if($hits.Count){$report+=$hits}else{$report+='No matching crash/performance lines in sampled tail.'}
 }
 $report+='--- End of report ---'
 $report | ForEach-Object {Protect-ReportLine ([string]$_)} | Set-Content -LiteralPath $dest -Encoding UTF8
 return $dest
}
# ------------------------------------------------------------------ Crashes --
# Nothing here runs inside the game or uploads anything.
# Faulting module and offset of game crashes, as Windows recorded them.
function Get-CrashEvents([DateTime]$since) {
 try{
  $found=@(Get-WinEvent -FilterHashtable @{LogName='Application';ProviderName='Application Error';StartTime=$since} -MaxEvents 200 -ErrorAction Stop |
   Where-Object {$_.Properties.Count -ge 8 -and [string]$_.Properties[0].Value -match '^(vodka|game_scarlett|phone-kit)'} | Select-Object -First 5)
 }catch{$found=@()}
 foreach($e in $found){
  $v=@($e.Properties | ForEach-Object {[string]$_.Value})
  "$($e.TimeCreated.ToUniversalTime().ToString('o')) | app=$($v[0]) | module=$($v[3]) $($v[4]) | code=$($v[6]) | offset=$($v[7])"
 }
 try{
  $hangs=@(Get-WinEvent -FilterHashtable @{LogName='Application';ProviderName='Application Hang';StartTime=$since} -MaxEvents 200 -ErrorAction Stop |
   Where-Object {$_.Properties.Count -ge 1 -and [string]$_.Properties[0].Value -match '^(vodka|game_scarlett)'} | Select-Object -First 3)
 }catch{$hangs=@()}
 foreach($e in $hangs){"$($e.TimeCreated.ToUniversalTime().ToString('o')) | app=$([string]$e.Properties[0].Value) | stopped responding"}
}
function Get-CrashLogs {
 foreach($sub in @('','logs','crashes','crash')){
  $dir=if($sub){Join-Path $Runner $sub}else{$Runner}
  Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue |
   Where-Object {$_.Name -match 'crash.*\.(log|txt)$' -and ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0}
 }
}
# Proof of a game crash after the given time: Windows itself recorded it. Files or
# log lines that merely mention a crash go in the report, never in an alert.
function Get-CrashEvidence([DateTime]$since) {
 @(Get-CrashEvents $since | Where-Object {$_ -match '\| app=(vodka|game_scarlett)' -and $_ -notmatch 'stopped responding|app=vodka[^|]*(launcher|setup|update)'})
}
# A crash that happened since setup was last open. The first run only sets the
# starting point, so an older crash is never announced, and each one only once.
function Get-NewCrash {
 $now=[DateTime]::UtcNow
 $last=[DateTime]::MinValue
 $known=[DateTime]::TryParse((Read-Setting 'last-check.txt'),[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::RoundtripKind,[ref]$last)
 Save-Setting 'last-check.txt' ($now.ToString('o'))
 if(!$known){return}
 Get-CrashEvidence $last.ToLocalTime()
}
# A window in front of everything else. True = Yes.
function Show-CrashPopup([string]$question) {
 $text=((Get-SorryText) -join "`n`n")+"`n`n"+$question
 # Yes/No + information icon + always on top.
 try{return ((New-Object -ComObject WScript.Shell).Popup($text,0,'CIA Services',0x1044) -eq 6)}
 catch{Show-Box (Get-SorryText) 'Yellow';return (Confirm-Step $question $true)}
}
function Open-Report([string]$path) {
 try{Start-Process -FilePath 'explorer.exe' -ArgumentList ('/select,"'+$path+'"') -ErrorAction Stop}catch{}
 $page=Get-ReportPage
 if($page){Open-Page $page}
}
function Test-CrashExitCode([long]$code) {
 $u=$code -band 0xFFFFFFFFL
 # NTSTATUS errors, except the code of a window closed by the player.
 return (($u -ge 0xC0000000L -and $u -le 0xCFFFFFFFL -and $u -ne 0xC000013AL) -or $u -eq 0x80000003L)
}
function Get-SorryText {
 @((T 'The game crashed, and we are sorry about that.' 'Le jeu a planté, et nous en sommes désolés.'),
   (T 'Please send us the crash report: we will fix the issue within 24 hours.' 'Envoyez-nous le rapport : nous réglerons le souci sous 24 h.'))
}
function Show-ReportReady([string]$path,[bool]$crash) {
 $page=Get-ReportPage
 while($true){
  Show-Header (T 'Your report is ready' 'Votre rapport est prêt')
  if($crash){Show-Box (Get-SorryText) 'Cyan'}
  Write-Host ''
  Say (T 'Saved in:' 'Enregistré dans :') 'White'
  Say (Split-Path -Parent $path) 'Cyan'
  Say (Split-Path -Leaf $path) 'Cyan'
  Write-Host ''
  Say (T 'Nothing was sent. Read the file and remove anything private first.' 'Rien n''a été envoyé. Relisez le fichier et retirez ce qui est privé.')
  if($page){Say (T 'Then open the report page and drop the file into it.' 'Ouvrez ensuite la page de signalement et déposez-y le fichier.')}
  else{Say (T 'Then send it to us on the page where you downloaded CIA Services.' 'Envoyez-le ensuite sur la page où vous avez téléchargé CIA Services.')}
  $items=@(@{Id='read';Key='1';Text=(T 'Read the report' 'Lire le rapport')},@{Id='folder';Key='2';Text=(T 'Open the folder' 'Ouvrir le dossier')})
  if($page){$items+=@{Id='page';Key='3';Text=(T 'Open the report page on GitHub' 'Ouvrir la page de signalement GitHub')}}
  $items+=@{Id='back';Key='0';Text=(T 'Done' 'Terminé')}
  switch(Select-Menu $items){
   'read' {try{Invoke-Item -LiteralPath $path -ErrorAction Stop}catch{Say (T 'Open the file yourself from the folder above.' 'Ouvrez le fichier depuis le dossier ci-dessus.') 'Yellow';Wait-Enter}}
   'folder' {try{Start-Process -FilePath 'explorer.exe' -ArgumentList ('/select,"'+$path+'"') -ErrorAction Stop}catch{Say $path;Wait-Enter}}
   'page' {Open-Page $page}
   'back' {return}
  }
 }
}
# The game's own process: it runs from the VODKA folder, the launcher does not count.
function Get-GameProcess {
 @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
  $_.ProcessName -match '^game_scarlett' -or
  ($_.ProcessName -match '^vodka' -and $_.ProcessName -notmatch 'launcher|setup|update|crash' -and $_.Path -and (Split-Path -Parent $_.Path) -eq $Runner)
 }) | Select-Object -First 1
}
# Opt-in. This window stays open beside the game and stops with it.
function Start-GuardedGame {
 if(!$Interactive){throw 'Crash detection needs a console window.'}
 Show-Header (T 'Play with crash detection' 'Jouer avec détection de crash')
 $game=Get-GameProcess
 if(!$game){
  $launcher=@((Join-Path $Runner 'vodka-launcher.exe'),(Join-Path (Split-Path -Parent $Runner) 'vodka-launcher.exe')) | Where-Object {Test-Path -LiteralPath $_ -PathType Leaf} | Select-Object -First 1
  if($launcher){Say (T 'Starting the VODKA launcher...' 'Démarrage du lanceur VODKA...');Start-Process -FilePath $launcher -WorkingDirectory (Split-Path -Parent $launcher)}
  else{Say (T 'Start the game the way you always do.' 'Lancez le jeu comme d''habitude.') 'White'}
  Say (T 'Waiting for the game...   0 = cancel' 'En attente du jeu...   0 = annuler') 'DarkGray'
  while(!$game){if((Read-KeyFor 2000) -eq '0'){return};$game=Get-GameProcess}
 }
 $since=Get-Date
 try{[void]$game.Handle}catch{} # Keeps the exit code readable once the game is gone.
 Write-Host ''
 Say (T 'Crash detection is on. Have fun!' 'Détection de crash active. Bon jeu !') 'Green'
 Say (T 'Leave this window open. 0 = stop watching (the game keeps running)' 'Laissez cette fenêtre ouverte. 0 = arrêter (le jeu continue)') 'DarkGray'
 while($true){
  try{if($game.HasExited){break}}catch{if(!(Get-GameProcess)){break}}
  if((Read-KeyFor 2000) -eq '0'){return}
 }
 Write-Host '';Say (T 'The game has closed. Checking...' 'Le jeu est fermé. Vérification...')
 Start-Sleep -Seconds 6 # Windows and the launcher write their logs just after.
 $evidence=@()
 try{if(Test-CrashExitCode ([long]$game.ExitCode)){$evidence+=('exit code 0x{0:X8}' -f ([long]$game.ExitCode -band 0xFFFFFFFFL))}}catch{}
 $evidence+=@(Get-CrashEvidence $since)
 if($evidence.Count -eq 0){Say (T 'The game closed normally. No crash found.' 'Le jeu s''est fermé normalement. Aucun crash trouvé.') 'Green';Wait-Enter;return}
 $path=New-CrashReport $evidence ''
 Save-Setting 'last-check.txt' ([DateTime]::UtcNow.ToString('o'))
 if(Show-CrashPopup (T 'Your report is ready. Open it now?' 'Votre rapport est prêt. L''ouvrir maintenant ?')){Open-Report $path}
 Show-ReportReady $path $true
}
function Invoke-CiaAction([string]$command) {
 if($command -eq 'Verify'){
  $groups=@(Get-Groups)
  Show-Section (T 'Requirements' 'Prérequis')
  Show-Groups $groups;Write-Host '';Show-FileDetails
  Show-Section 'CIA Services'
  $s=Get-InstallState;Show-Status $s.Name 'CIA Services' $s.Detail;Test-InstalledFiles
  return (@($groups | Where-Object {!$_.OK}).Count -eq 0)
 }
 if($command -eq 'Diagnostic'){
  Say (T 'Creates a text file with the VODKA and VISE errors, mod versions and basic' 'Crée un fichier texte avec les erreurs VODKA et VISE, les versions et le')
  Say (T 'hardware details. No game saves, no memory dumps, nothing sent.' 'matériel. Ni sauvegardes, ni vidages mémoire, aucun envoi.')
  Write-Host ''
  $path=New-CrashReport @(Get-CrashEvidence (Get-Date).AddHours(-2)) (Read-Host ('  '+(T 'What happened? (optional)' 'Que s''est-il passé ? (facultatif)')))
  if($Action -eq 'Menu'){Show-ReportReady $path $false}else{Say $path 'Cyan'}
  return $true
 }
 Ensure-Closed
 switch($command){
  'Repair' {Say (T 'Checks dependencies and restores CIA Services from this ZIP.' 'Vérifie les prérequis et restaure CIA Services depuis ce ZIP.')}
  'Install' {Say (T 'Installs or updates CIA Services. The previous version is backed up.' 'Installe ou met à jour CIA Services. L''ancienne version est sauvegardée.')}
  'MapOff' {Say (T 'Diagnostic install: all CIA Services map pins are disabled.' 'Installation de diagnostic : tous les repères de CIA Services sont désactivés.') 'Yellow'}
  'Suspend' {Say (T 'Takes CIA Services out of the game for a test. Nothing is lost.' 'Retire CIA Services du jeu pour un test. Rien n''est perdu.')}
  'Resume' {Say (T 'Puts CIA Services back in the game.' 'Remet CIA Services dans le jeu.')}
  'Uninstall' {Say (T 'Removes CIA Services and keeps a backup. Other mods and saves stay.' 'Retire CIA Services et garde une sauvegarde. Le reste n''est pas touché.')}
 }
 Write-Host ''
 Say (Shorten $Runner 72) 'Cyan'
 if(!(Confirm-Step (T 'Continue in this folder?' 'Continuer dans ce dossier ?') ($command -eq 'Install'))){Say (T 'Cancelled.' 'Annulé.');return $true}
 Ensure-Closed
 Assert-PlainPath $State
 if($command -in @('Install','Repair','MapOff','Resume')){
  if($command -ne 'Resume'){
   if(Test-Path -LiteralPath (Join-Path $State 'suspended')){throw (T 'Resume CIA Services first.' 'Réactivez CIA Services avant de continuer.')}
   if(Test-Newer (Get-InstallState).Release $Version){throw (T 'Use the newer setup to avoid a downgrade.' 'Utilisez le programme plus récent pour éviter une rétrogradation.')}
   $checked=Read-Manifest
  }
  if(!(Ensure-Dependencies)){Say (T 'Setup stopped. CIA Services was not changed.' 'Installation interrompue. CIA Services reste inchangé.');return $false}
  Ensure-Closed
 }
 switch($command){
  'Repair' {
   $record=Join-Path $State 'installed.json'
   $off=$false
   if(Test-Path -LiteralPath $record){
    try{$off=(Get-Content -LiteralPath $record -Raw | ConvertFrom-Json).mapMode -eq 'off'}catch{}
   }
   Install-CiaServices $off $checked
  }
  'Install' {Install-CiaServices $false $checked}
  'MapOff' {Install-CiaServices $true $checked}
  'Uninstall' {Uninstall-CiaServices}
  'Suspend' {Set-Suspension $true}
  'Resume' {Set-Suspension $false}
 }
 Save-Setting 'target.txt' $Runner
 return $true
}
function Invoke-MenuAction([string]$command,[string]$title) {
 Show-Header $title
 Write-Host ''
 try{[void](Invoke-CiaAction $command)}
 catch{Show-Box @((T 'This did not work:' 'Cela n''a pas fonctionné :')) 'Red';Say $_.Exception.Message 'Red'}
 if($command -ne 'Diagnostic'){Write-Host '';Wait-Enter}
}
$Lang=if((Read-Setting 'language.txt') -eq 'fr'){'fr'}else{'en'}
try {
 try{[Console]::OutputEncoding=[Text.Encoding]::UTF8}catch{}
 $Runner=Get-Runner
 if(!$Runner){Say (T 'Cancelled.' 'Annulé.');exit 0}
 $State=Join-Path $Runner '.cia-services'
 if($Action -ne 'Menu'){
  Show-Header $Action
  if(Invoke-CiaAction $Action){exit 0}else{exit 1}
 }
 $latest=Request-CiaRelease
 while($true){
  # The window may have stayed open while the player was in the game.
  $crash=@(Get-NewCrash)
  if($crash.Count -and (Show-CrashPopup (T 'Create the crash report now?' 'Créer le rapport de crash maintenant ?'))){
   $path=New-CrashReport $crash '';Open-Report $path;Show-ReportReady $path $true
  }
  Show-Header (T 'Your setup' 'Votre installation')
  $groups=@(Get-Groups);Show-Groups $groups
  Say (Shorten $Runner 70) 'DarkGray'
  $s=Get-InstallState;Show-Status $s.Name 'CIA Services' $s.Detail
  $installText=T 'Install or update CIA Services' 'Installer ou mettre à jour CIA Services'
  $options=@()
  if($latest -and (Test-Newer $latest.Version $Version) -and (Test-Newer $latest.Version $s.Release) -and $s.Name -ne 'paused'){
   $options+=@{Id='Online';Key='U';Text=((T 'Get CIA Services ' 'Obtenir CIA Services ')+$latest.Version);Note='GitHub'}
  }
  if($s.Name -eq 'paused'){
   $options+=@{Id='Resume';Key='1';Text=(T 'Resume CIA Services' 'Réactiver CIA Services')}
  }else{
   if(!(Test-Newer $s.Release $Version)){
    if($s.Name -ne 'ok'){$options+=@{Id='Install';Key='1';Text=$installText}}
    if($s.Name -in @('bad','ok')){$options+=@{Id='Repair';Key='2';Text=(T 'Repair installation' 'Réparer l''installation')}}
   }else{Say (T 'A newer version is installed.' 'Une version plus récente est installée.') 'Cyan'}
  }
  $options+=@{Id='Diagnostic';Key='3';Text=(T 'Create a crash report' 'Créer un rapport de crash')}
  if($s.Release -and $s.Name -ne 'paused'){$options+=@{Id='Uninstall';Key='4';Text=(T 'Uninstall CIA Services' 'Désinstaller CIA Services')}}
  $options+=@(
   @{Id='Lang';Key='L';Text=(T 'Français' 'English')},
   @{Id='Exit';Key='0';Text=(T 'Exit' 'Quitter')})
  $choice=Select-Menu $options
  switch($choice){
   'Online' {try{Install-CiaUpdate $latest}catch{Say $_.Exception.Message 'Red'};Wait-Enter}
   'Exit' {exit 0}
   'Resume' {Invoke-MenuAction 'Resume' (T 'Resume CIA Services' 'Réactiver CIA Services')}
   'Lang' {$Lang=if($Lang -eq 'fr'){'en'}else{'fr'};Save-Setting 'language.txt' $Lang}
   'Repair' {Invoke-MenuAction 'Repair' (T 'Repair installation' 'Réparer l''installation')}
   'Install' {Invoke-MenuAction 'Install' $installText}
   'Diagnostic' {Invoke-MenuAction 'Diagnostic' (T 'Create a crash report' 'Créer un rapport de crash')}
   'Uninstall' {Invoke-MenuAction 'Uninstall' (T 'Uninstall' 'Désinstaller')}
  }
 }
} catch {
 Write-Host '';Say ((T 'ERROR: ' 'ERREUR : ')+$_.Exception.Message) 'Red'
 exit 1
}
