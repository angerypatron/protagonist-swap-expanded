# Writes src\roster.rs from Modmee's plugins/modmee_people.txt.
#
#   powershell -File tools\gen-roster.ps1 -People <path to modmee_people.txt>
param([Parameter(Mandatory)][string]$People)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $PSScriptRoot

# The game's model key is the low 64 bits of MurmurHash3 x64 128 with seed 0.
# See Austin Appleby's public-domain MurmurHash3 and Modmee's name64.py.
Add-Type -TypeDefinition @'
using System;
using System.Text;

public static class RosterModelKey
{
    private const ulong C1 = 0x87c37b91114253d5UL;
    private const ulong C2 = 0x4cf5ad432745937fUL;

    private static ulong Rotate(ulong value, int bits)
    {
        return (value << bits) | (value >> (64 - bits));
    }

    private static ulong Mix(ulong value)
    {
        unchecked
        {
            value = (value ^ (value >> 33)) * 0xff51afd7ed558ccdUL;
            value = (value ^ (value >> 33)) * 0xc4ceb9fe1a85ec53UL;
            return value ^ (value >> 33);
        }
    }

    public static ulong FromName(string model)
    {
        byte[] bytes = Encoding.ASCII.GetBytes(model);
        ulong h1 = 0, h2 = 0;
        int offset = 0;
        unchecked
        {
            for (; offset + 16 <= bytes.Length; offset += 16)
            {
                h1 ^= Rotate(BitConverter.ToUInt64(bytes, offset) * C1, 31) * C2;
                h1 = (Rotate(h1, 27) + h2) * 5 + 0x52dce729;
                h2 ^= Rotate(BitConverter.ToUInt64(bytes, offset + 8) * C2, 33) * C1;
                h2 = (Rotate(h2, 31) + h1) * 5 + 0x38495ab5;
            }

            ulong low = 0, high = 0;
            int remaining = bytes.Length - offset;
            for (int i = 0; i < Math.Min(remaining, 8); i++)
                low |= (ulong)bytes[offset + i] << (i * 8);
            for (int i = 8; i < remaining; i++)
                high |= (ulong)bytes[offset + i] << ((i - 8) * 8);

            h1 ^= Rotate(low * C1, 31) * C2;
            h2 ^= Rotate(high * C2, 33) * C1;
            h1 ^= (ulong)bytes.Length;
            h2 ^= (ulong)bytes.Length;
            h1 += h2;
            h2 += h1;
            return Mix(h1) + Mix(h2);
        }
    }
}
'@

# The ids and names the earlier versions gave the characters they offered: kept, so that a settings
# file of an earlier version still names the same character.
$kept = @{
    'cs_nastydimez_baelux'     = @('baelux', 'Bae-Luxe')
    'cs_nastydimez_roxyrashad' = @('roxy', 'Roxy')
    'cs_boobie_ike'            = @('boobie', 'Boobie Ike')
    'cs_drequan'               = @('drequan', "Dre'Quan")
    'cs_brian_heder'           = @('brian', 'Brian Heder')
    'cs_mia_caminos'           = @('mia', 'Mia')
    'cs_lori_heder'            = @('lori', 'Lori')
}
# Existing classifications for story models without a gender label in Modmee.
$women = -split @'
alicia andrea annabelle bianca_celestino briana cal_sister camila_fuentes cecilia_richardson
cellerica_cassie cellerica_jenna cellerica_lauren cellerica_megan cellerica_natalie cerise darianna
debora emelda erin_henshaw evelyn_andrews farmer_wendy hammerlady hotel_widow hotelwoman iris
isabella jacki jada_watts janet janice jaylah kat lexy_campbell linda liz_jackson lorena_caminos
lori_heder mam_matthews mandy marissa_tercio marta_ruiz maryam_ansari mia_caminos missy mommy
monalisa nancy_buchanan nastydimez_baelux nastydimez_roxyrashad nicole petra_navarro pricilla_pace
raina_koleva rhonda rita rosella_gallo selina shanese shirley_baker stefanie swamp_witch valentina
vanessa vicki yolanda yvonne zaria_luckett
'@
$men = -split @'
abe_gonzales abel alvan_west andres_deleon andrew_node andy arnold_rubio artim beau_carson
benedict_halifax benicio_banda bert big_mike billy bledar boobie_ike bret_vogel brian_bradley
brian_heder buck_wilder bud buddy_krever burim cal cal_brother_in_law carter_abbott cesar_navarro
chart_bachelor chart_bestman chart_friend chester chester_fuller chuck cullen danny dante_fresh
dardan dave dealergoon_joe dealergoon_milton diego_lamora dodo_steve donatello_lambrini donnie doug
dr_bill dr_ray_dangelo drequan dylan_mac elonzo emilio_rayos enrique_romero erjon ernesto
fabien_larouche farmer_ronny felipe felixtheten florencio floyd_martin francisco_delgado frank
freddie gabriel gil_reynolds giorgio_gallo gustavo_herrera hank hector_bookie herbert_watson
hollow_earther hotel_playboy jackson_strap jalen_wang jasir jeff jeremy jerry_turner jimmy_de_santa
jimmy_speargunguy joe_lannuzzi joey jose_bermudez judd_beavan justin_tipman kamal karim
kenny_brewster kent_andrews kent_paul kenton_rees kevin_kueh kordell_grant kyle lance_the_dancer
lavaughn levi little_sal lucia_dad luis maleek_rivers manny_muscles manuel marcel marco
mario_the_dancer marv_carpenter mattia merman mike_jimenez mister_mangrove moses_watkins naked_john
nate_bozer noah nolan_crockett omar_dawoud papa_audacity percy pete_galecki phil_cassidy phil_jr
pilot_pete randy_kozlov raul raymond ricky_billysgang ricky_miller rob_car_salesman
rocky_chavez roman_olson roscoe royce santiago_lamora santino shane theo thiago todd_bancroft tyler
tyrone_havenall tyrone_russo vinny_capsik wade_howard wesley_simmons wyman yago_jimenez
yasmani_cabrera zach zeek
'@

$titleCase = [Globalization.CultureInfo]::InvariantCulture.TextInfo
$rows = foreach ($line in Get-Content -LiteralPath $People -Encoding UTF8) {
    $line = $line.Trim()
    if (-not $line -or $line.StartsWith('#') -or $line.StartsWith(';')) { continue }

    $parts = $line -split '=', 2
    $model = $parts[0].Trim().ToLowerInvariant()
    if ($model -cnotmatch '^[a-z0-9_]+$') { throw "Invalid model name: $model" }
    if ($model -eq 'cs_null') { continue } # Cutscene stand-in.

    $id = $model -replace '^cs_', ''
    $label = if ($parts.Count -eq 2) { $parts[1].Trim() } else { '' }
    $kind = if ($label -match '\bwoman\b') { 'f' }
        elseif ($label -match '\bman\b') { 'm' }
        elseif ($model -match '^[a-z]+_([fm])_[moxyz]_') { $Matches[1] }
        elseif ($model -like 'cs_*' -and $women -contains $id) { 'f' }
        elseif ($model -like 'cs_*' -and $men -contains $id) { 'm' }
        else { '?' }
    $category = if ($model -like 'cs_*') { 'Story' } else { 'Ambient' }
    $name = if ($label) { $label } else { $titleCase.ToTitleCase($id.Replace('_', ' ')) }
    if ($kept.ContainsKey($model)) { $id, $name = $kept[$model] }
    [pscustomobject]@{ Id = $id; Name = $name; Key = [RosterModelKey]::FromName($model); Kind = $kind; Category = $category }
}
$rows = @($rows | Sort-Object Name, Id)
if (-not $rows.Count) { throw 'No character models found' }
if (($rows.Id | Sort-Object -Unique).Count -ne $rows.Count) { throw 'Two characters with the same id' }
if (($rows.Key | Sort-Object -Unique).Count -ne $rows.Count) { throw 'Two characters with the same model key' }

$sb = New-Object Text.StringBuilder
[void]$sb.Append("//! Generated by tools\gen-roster.ps1 from Modmee's plugins/modmee_people.txt.`n")
[void]$sb.Append("//! Each row holds the settings ID, label, model key, gender group and category.`n")
[void]$sb.Append("//! Gender groups use b'f' for women, b'm' for men and b'?' when unspecified.`n`n")
[void]$sb.Append("#[derive(Clone, Copy, PartialEq, Eq)]`npub enum Category { Story, Ambient }`n`n")
[void]$sb.Append("#[rustfmt::skip]`npub const ALL: &[(&str, &str, u64, u8, Category)] = &[`n")
foreach ($r in $rows) {
    $n = $r.Name.Replace('\', '\\').Replace('"', '\"')
    $k = '{0:x16}' -f $r.Key
    [void]$sb.Append(('    ("{0}", "{1}", 0x{2}_{3}_{4}_{5}, b''{6}'', Category::{7}),' -f $r.Id, $n, $k.Substring(0, 4), $k.Substring(4, 4), $k.Substring(8, 4), $k.Substring(12, 4), $r.Kind, $r.Category) + "`n")
}
[void]$sb.Append("];`n")
[IO.File]::WriteAllText((Join-Path $here 'src\roster.rs'), $sb.ToString(), (New-Object Text.UTF8Encoding($false)))
"src\roster.rs written: $(@($rows).Count) characters: $(@($rows | Where-Object Kind -eq 'f').Count) women, $(@($rows | Where-Object Kind -eq 'm').Count) men, $(@($rows | Where-Object Kind -eq '?').Count) not told by the name"
