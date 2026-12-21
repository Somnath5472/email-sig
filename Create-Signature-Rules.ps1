<#
  Fortuna email signature banners -> Exchange Online mail flow rules
  Run in PowerShell. Steps are in README.txt.

  1) Pilot (only digital.mktg@fortunaindia.com gets the banner):   .\Create-Signature-Rules.ps1 -BaseUrl 'https://fortunaglobals.com/email-sig'
  2) Go live for everyone:                                         .\Create-Signature-Rules.ps1 -BaseUrl 'https://fortunaglobals.com/email-sig' -GoLive
  3) Remove every FSIG rule:                                       .\Create-Signature-Rules.ps1 -RemoveAll
#>
param(
  [string]$BaseUrl = 'https://fortunaglobals.com/email-sig',
  [string]$AdminUser = 'digital.mktg@fortunaindia.com',
  [string]$LinkTimelyBio = 'https://fortunaglobals.com/',
  [string]$LinkIntersec = 'https://intersecglobal.ae.messefrankfurt.com/dubai/en/about.html',
  [bool]$SkipReplies = $false,
  [bool]$IncludeInternal = $true,
  [string[]]$PilotUsers = @('digital.mktg@fortunaindia.com','dealersales@fortunaindia.com'),
  [switch]$GoLive,
  [switch]$RemoveAll
)
$ErrorActionPreference = 'Stop'
$BaseUrl = $BaseUrl.TrimEnd('/')
$GroupUAE = 'FSIG-UAE-Staff'
$GroupSouth = 'FSIG-South-Staff'

if (-not (Get-Module -ListAvailable -Name ExchangeOnlineManagement)) {
  Write-Host 'Installing ExchangeOnlineManagement module (free, from Microsoft)...'
  Install-Module ExchangeOnlineManagement -Scope CurrentUser -Force -AllowClobber
}
Import-Module ExchangeOnlineManagement
Connect-ExchangeOnline -UserPrincipalName $AdminUser -ShowBanner:$false

# remove old FSIG rules (safe to re-run)
Get-TransportRule | Where-Object { $_.Name -like 'FSIG *' } | ForEach-Object { Remove-TransportRule -Identity $_.Guid.ToString() -Confirm:$false }
if ($RemoveAll) { Write-Host 'All FSIG rules removed.'; Disconnect-ExchangeOnline -Confirm:$false; return }

# groups for UAE office and South (Hyderabad) team. Put one email per line in the .txt files.
function Ensure-Group($name, $file) {
  $created = $false
  if (-not (Get-DistributionGroup -Identity $name -ErrorAction SilentlyContinue)) {
    New-DistributionGroup -Name $name -Type Security | Out-Null
    Set-DistributionGroup -Identity $name -HiddenFromAddressListsEnabled $true
    $created = $true
  }
  $path = Join-Path $PSScriptRoot $file
  if (Test-Path $path) {
    Get-Content $path | Where-Object { $_ -match '@' } | ForEach-Object {
      $em = $_.Trim()
      try { Add-DistributionGroupMember -Identity $name -Member $em -ErrorAction Stop } catch { Write-Host ("  skip {0}: {1}" -f $em, $_.Exception.Message) }
    }
  }
  return $created
}
$c1 = Ensure-Group $GroupUAE 'uae_members.txt'
$c2 = Ensure-Group $GroupSouth 'south_members.txt'
if ($c1 -or $c2) { Write-Host 'Groups created. Waiting 60 seconds for Microsoft to sync them...'; Start-Sleep -Seconds 60 }

function Resolve-Url($u) {
  if ($u -eq '@TIMELYBIO') { return $LinkTimelyBio }
  if ($u -eq '@INTERSEC') { return $LinkIntersec }
  return $u
}
function Get-Html($w) {
  $img = '<img src="' + $BaseUrl + '/' + $w.File + '" width="600" height="100" alt="' + $w.Alt + '" style="display:block;border:0;width:600px;height:100px;max-width:100%">'
  $u = Resolve-Url $w.Url
  if (-not $u) { $u = 'https://fortunaglobals.com/' }
  if ($u) {
    $sep = '?'; if ($u -match '\?') { $sep = '&' }
    $u = $u + $sep + 'utm_source=email-signature&utm_medium=email&utm_campaign=' + $w.Camp + '&utm_content=' + $w.Id
    $u = $u.Replace('&', '&amp;')
    $img = '<a href="' + $u + '" target="_blank">' + $img + '</a>'
  }
  return '<table cellpadding="0" cellspacing="0" border="0" style="margin-top:14px"><tr><td>' + $img + '</td></tr></table>'
}

# Windows are listed in priority order: South, UAE, India, All. First matching rule wins (StopRuleProcessing).
$Windows = @(
  @{Id='ugadi';Camp='greeting';Name='ugadi';Aud='SOUTH';Start='2027-04-05';End='2027-04-08';File='2027-04-05_ugadi_south.png';Alt='Ugadi Subhakankshalu.';Url=''}
  @{Id='onam';Camp='greeting';Name='onam';Aud='SOUTH';Start='2027-09-11';End='2027-09-13';File='2027-09-11_onam_south.png';Alt='Happy Onam.';Url=''}
  @{Id='intersec-live';Camp='intersec';Name='intersec-live';Aud='UAE';Start='2027-01-04';End='2027-01-14';File='2027-01-04_intersec-live_uae.png';Alt='We&#x27;re at Intersec Global, 12-14 Jan. Let&#x27;s meet in Dubai.';Url='@INTERSEC'}
  @{Id='ramadan-kareem';Camp='greeting';Name='ramadan-kareem';Aud='UAE';Start='2027-02-07';End='2027-02-14';File='2027-02-07_ramadan-kareem_uae.png';Alt='Ramadan Kareem.';Url=''}
  @{Id='ramadan-rosters';Camp='product';Name='ramadan-rosters';Aud='UAE';Start='2027-02-15';End='2027-03-07';File='2027-02-15_ramadan-rosters_uae.png';Alt='Ramadan hours, scheduled in minutes.';Url='https://fortunaglobals.com/cloud-based-attendance-management-system/'}
  @{Id='hijri-new-year';Camp='greeting';Name='hijri-new-year';Aud='UAE';Start='2027-06-06';End='2027-06-08';File='2027-06-06_hijri-new-year_uae.png';Alt='Happy Hijri New Year.';Url=''}
  @{Id='midday-break';Camp='industry';Name='midday-break';Aud='UAE';Start='2027-06-15';End='2027-07-04';File='2027-06-15_midday-break_uae.png';Alt='Plan every outdoor shift around the midday break.';Url='https://fortunaglobals.com/construction-site-attendance/'}
  @{Id='prophets-birthday';Camp='greeting';Name='prophets-birthday';Aud='UAE';Start='2027-08-13';End='2027-08-15';File='2027-08-13_prophets-birthday_uae.png';Alt='Warm wishes on the Prophet&#x27;s Birthday.';Url=''}
  @{Id='sankranti-pongal';Camp='greeting';Name='sankranti-pongal';Aud='INDIA';Start='2027-01-13';End='2027-01-16';File='2027-01-13_sankranti-pongal_india.png';Alt='Happy Sankranti and Pongal.';Url=''}
  @{Id='republic-day';Camp='greeting';Name='republic-day';Aud='INDIA';Start='2027-01-24';End='2027-01-27';File='2027-01-24_republic-day_india.png';Alt='Happy Republic Day. Made in India since 1996.';Url=''}
  @{Id='timelybio-w1';Camp='timelybio-drive';Name='timelybio-w1';Aud='INDIA';Start='2027-02-07';End='2027-02-12';File='2027-02-07_timelybio-w1_india.png';Alt='Still fixing attendance in Excel at month-end? Book a free timely.bio demo.';Url='@TIMELYBIO'}
  @{Id='timelybio-w2';Camp='timelybio-drive';Name='timelybio-w2';Aud='INDIA';Start='2027-02-13';End='2027-02-18';File='2027-02-13_timelybio-w2_india.png';Alt='Your field team marks attendance from their phone, with GPS. See how.';Url='@TIMELYBIO'}
  @{Id='timelybio-w3';Camp='timelybio-drive';Name='timelybio-w3';Aud='INDIA';Start='2027-02-19';End='2027-02-24';File='2027-02-19_timelybio-w3_india.png';Alt='Proxy attendance stops here: face recognition with liveness detection.';Url='@TIMELYBIO'}
  @{Id='timelybio-w4';Camp='timelybio-drive';Name='timelybio-w4';Aud='INDIA';Start='2027-02-25';End='2027-02-28';File='2027-02-25_timelybio-w4_india.png';Alt='Payroll-ready timesheets without the month-end scramble. Book a free demo.';Url='@TIMELYBIO'}
  @{Id='contract-labour';Camp='product';Name='contract-labour';Aud='INDIA';Start='2027-03-01';End='2027-03-07';File='2027-03-01_contract-labour_india.png';Alt='Every contractor, every shift, every site.';Url='https://fortunaglobals.com/contract-labour-management-system/'}
  @{Id='fy-close';Camp='timelybio-fy';Name='fy-close';Aud='INDIA';Start='2027-03-13';End='2027-03-19';File='2027-03-13_fy-close_india.png';Alt='Close FY 2026-27 without the month-end scramble. See timely.bio.';Url='@TIMELYBIO'}
  @{Id='holi';Camp='greeting';Name='holi';Aud='INDIA';Start='2027-03-20';End='2027-03-23';File='2027-03-20_holi_india.png';Alt='Happy Holi.';Url=''}
  @{Id='new-fy-partners';Camp='proof';Name='new-fy-partners';Aud='INDIA';Start='2027-03-28';End='2027-04-04';File='2027-03-28_new-fy-partners_india.png';Alt='Join 500+ Fortuna channel partners this financial year.';Url='https://fortunaglobals.com/biometric-hardware-partner-program/'}
  @{Id='back-to-school-in';Camp='industry';Name='back-to-school-in';Aud='INDIA';Start='2027-06-01';End='2027-06-14';File='2027-06-01_back-to-school-in_india.png';Alt='New term, accurate attendance from day one.';Url='https://fortunaglobals.com/school-attendance-system/'}
  @{Id='independence-day';Camp='greeting';Name='independence-day';Aud='INDIA';Start='2027-08-12';End='2027-08-16';File='2027-08-12_independence-day_india.png';Alt='Happy Independence Day.';Url=''}
  @{Id='ganesh';Camp='greeting';Name='ganesh';Aud='INDIA';Start='2027-09-03';End='2027-09-05';File='2027-09-03_ganesh_india.png';Alt='Happy Ganesh Chaturthi.';Url=''}
  @{Id='gated-communities';Camp='industry';Name='gated-communities';Aud='INDIA';Start='2027-10-01';End='2027-10-05';File='2027-10-01_gated-communities_india.png';Alt='Residents in, strangers checked. Gate access for communities.';Url='https://fortunaglobals.com/gated-community-access-control-system/'}
  @{Id='durga-puja';Camp='greeting';Name='durga-puja';Aud='INDIA';Start='2027-10-06';End='2027-10-10';File='2027-10-06_durga-puja_india.png';Alt='Shubho Bijoya and Happy Dussehra, from Kolkata to you.';Url=''}
  @{Id='festive-peak';Camp='industry';Name='festive-peak';Aud='INDIA';Start='2027-10-11';End='2027-10-26';File='2027-10-11_festive-peak_india.png';Alt='Peak season shifts, zero buddy punching.';Url='https://fortunaglobals.com/face-recognition-attendance-system/'}
  @{Id='guru-nanak';Camp='greeting';Name='guru-nanak';Aud='INDIA';Start='2027-11-13';End='2027-11-14';File='2027-11-13_guru-nanak_india.png';Alt='Warm wishes on Gurpurab.';Url=''}
  @{Id='intersec-teaser';Camp='intersec';Name='intersec-teaser';Aud='ALL';Start='2026-12-10';End='2026-12-20';File='2026-12-10_intersec-teaser_all.png';Alt='Meet Fortuna at Intersec Global, Dubai World Trade Centre, 12-14 Jan.';Url='@INTERSEC'}
  @{Id='christmas';Camp='greeting';Name='christmas';Aud='ALL';Start='2026-12-21';End='2026-12-27';File='2026-12-21_christmas_all_v2.png';Alt='Season&#x27;s greetings from everyone at Fortuna.';Url=''}
  @{Id='new-year';Camp='greeting';Name='new-year';Aud='ALL';Start='2026-12-28';End='2027-01-03';File='2026-12-28_new-year_all.png';Alt='Here&#x27;s to a secure, on-time 2027.';Url=''}
  @{Id='intersec-followup';Camp='intersec';Name='intersec-followup';Aud='ALL';Start='2027-01-17';End='2027-01-23';File='2027-01-17_intersec-followup_all.png';Alt='Missed us at Intersec? Book a demo.';Url='@INTERSEC'}
  @{Id='liveness';Camp='product';Name='liveness';Aud='ALL';Start='2027-01-28';End='2027-02-06';File='2027-01-28_liveness_all.png';Alt='Real faces only. Liveness detection stops proxy punches.';Url='https://fortunaglobals.com/face-recognition-attendance-system/'}
  @{Id='eid-al-fitr';Camp='greeting';Name='eid-al-fitr';Aud='ALL';Start='2027-03-08';End='2027-03-12';File='2027-03-08_eid-al-fitr_all.png';Alt='Eid Mubarak.';Url=''}
  @{Id='foundation-day';Camp='milestone';Name='foundation-day';Aud='ALL';Start='2027-03-24';End='2027-03-27';File='2027-03-24_foundation-day_all.png';Alt='31 years of building in India. Thank you for being part of it.';Url=''}
  @{Id='labour-day';Camp='product';Name='labour-day';Aud='ALL';Start='2027-04-28';End='2027-05-02';File='2027-04-28_labour-day_all.png';Alt='Honouring the people who build. Attendance that&#x27;s fair to every worker.';Url='https://fortunaglobals.com/contract-labour-management-system/'}
  @{Id='eid-al-adha';Camp='greeting';Name='eid-al-adha';Aud='ALL';Start='2027-05-15';End='2027-05-19';File='2027-05-15_eid-al-adha_all.png';Alt='Eid al-Adha Mubarak.';Url=''}
  @{Id='construction';Camp='industry';Name='construction';Aud='ALL';Start='2027-05-20';End='2027-06-05';File='2027-05-20_construction_all.png';Alt='Attendance at the site gate, not in a paper register.';Url='https://fortunaglobals.com/construction-site-attendance/'}
  @{Id='developers-api';Camp='product';Name='developers-api';Aud='ALL';Start='2027-07-05';End='2027-07-25';File='2027-07-05_developers-api_all.png';Alt='Plug Fortuna devices into your software with our API.';Url='https://fortunaglobals.com/biometric-device-api-integration/'}
  @{Id='canteen';Camp='product';Name='canteen';Aud='ALL';Start='2027-07-26';End='2027-08-11';File='2027-07-26_canteen_all.png';Alt='Meal counts that match the headcount. No coupons.';Url='https://fortunaglobals.com/canteen-management-system/'}
  @{Id='visitor';Camp='product';Name='visitor';Aud='ALL';Start='2027-08-17';End='2027-09-02';File='2027-08-17_visitor_all.png';Alt='Know who&#x27;s in your building, and why.';Url='https://fortunaglobals.com/visitor-management-system/'}
  @{Id='teachers-day';Camp='industry';Name='teachers-day';Aud='ALL';Start='2027-09-06';End='2027-09-10';File='2027-09-06_teachers-day_all.png';Alt='More time teaching, less time on roll call.';Url='https://fortunaglobals.com/school-attendance-system/'}
  @{Id='vision-x';Camp='product';Name='vision-x';Aud='ALL';Start='2027-09-14';End='2027-09-30';File='2027-09-14_vision-x_all.png';Alt='Your CCTV cameras can now mark attendance.';Url='https://fortunaglobals.com/vision-x-cctv-attendance-system/'}
  @{Id='diwali';Camp='greeting';Name='diwali';Aud='ALL';Start='2027-10-27';End='2027-11-01';File='2027-10-27_diwali_all.png';Alt='Wishing you a bright and prosperous Diwali.';Url=''}
  @{Id='customers-20k';Camp='proof';Name='customers-20k';Aud='ALL';Start='2027-11-02';End='2027-11-12';File='2027-11-02_customers-20k_all.png';Alt='20,000+ organisations rely on Fortuna.';Url='https://www.fortunaglobals.com/'}
  @{Id='field-staff';Camp='timelybio-field';Name='field-staff';Aud='ALL';Start='2027-11-15';End='2027-11-30';File='2027-11-15_field-staff_all.png';Alt='Attendance for teams that never sit at a desk. Try GPS attendance on timely.bio.';Url='@TIMELYBIO'}
)
$Default = @{Id='default';Camp='evergreen';Name='default';Aud='ALL';File='default_evergreen_all.png';Alt='Building biometric systems in India since 1996.';Url='https://www.fortunaglobals.com/'}

$priority = @(Get-TransportRule).Count
function New-SigRule($w, $name, $act, $exp) {
  $p = @{
    Name = $name
    FromScope = 'InOrganization'
    ApplyHtmlDisclaimerText = (Get-Html $w)
    ApplyHtmlDisclaimerLocation = 'Append'
    ApplyHtmlDisclaimerFallbackAction = 'Ignore'
    StopRuleProcessing = $true
    Mode = 'Enforce'
    Priority = $script:priority
    Comments = 'Fortuna email signature campaign banner. Managed by script, safe to delete.'
  }
  if ($act) { $p.ActivationDate = $act }
  if ($exp) { $p.ExpiryDate = $exp }
  switch ($w.Aud) {
    'UAE'   { $p.FromMemberOf = $GroupUAE }
    'SOUTH' { $p.FromMemberOf = $GroupSouth }
    'INDIA' { $p.ExceptIfFromMemberOf = $GroupUAE }
  }
  if (-not $IncludeInternal) { $p.SentToScope = 'NotInOrganization' }
  if (-not $GoLive) { $p.From = $PilotUsers }
  if ($SkipReplies) { $p.ExceptIfSubjectMatchesPatterns = '^(RE|FW|FWD)\s*:' }
  New-TransportRule @p | Out-Null
  $script:priority++
}

foreach ($w in $Windows) {
  $off = '+05:30'; if ($w.Aud -eq 'UAE') { $off = '+04:00' }
  $act = [DateTimeOffset]::Parse($w.Start + 'T00:00:00' + $off).UtcDateTime
  $exp = [DateTimeOffset]::Parse($w.End + 'T00:00:00' + $off).AddDays(1).UtcDateTime
  $name = 'FSIG ' + $w.Start + ' ' + $w.Name
  New-SigRule $w $name $act $exp
  Write-Host ('created: ' + $name + '  [' + $w.Aud + ']  ' + $w.Start + ' to ' + $w.End)
}
# default banner for any day with no campaign (lowest priority, no dates)
New-SigRule $Default 'FSIG zz default evergreen' $null $null
Write-Host 'created: FSIG zz default evergreen'

if ($GoLive) { Write-Host 'LIVE: every mail sent by anyone in the company (internal and external, new, reply, forward) gets the banner.' } else { Write-Host ('PILOT mode: only ' + ($PilotUsers -join ', ') + ' get the banner. Re-run with -GoLive when happy.') }
Get-TransportRule | Where-Object { $_.Name -like 'FSIG *' } | Sort-Object Priority | Format-Table Name, State, Priority, ActivationDate, ExpiryDate -AutoSize
Disconnect-ExchangeOnline -Confirm:$false
