# Moves the texture files that the detailed ships no longer use into "to be deleted", a folder at the top of the repository.
# Double-click clean_old_ship_files.bat to run it. It is safe to run again: what has been moved already is passed over.
#
# Only the files named below are moved, by their exact names, each with its normal map (_n) and its .import files.
# A ship is left alone if any of the files her new model needs is missing. Nothing is deleted.
# The folder keeps itself out of Git, so the moved files show up as deleted in the next commit.

$ErrorActionPreference = 'Stop'
$base = 'deck_planks', 'hull_band', 'hull_bottom', 'hull_planks', 'hull_tarred', 'wood_light'      # every ship from build_ships.py had these

# ship = what else is out of use; what her new model must have beside it before anything is moved (as well as the timber and spar textures)
$ships = [ordered]@{
    'barca'    = @{ old = @('sail_sq_11');                new = @('sail_barca') }                                     # Stage 1.94
    'barinel'  = @{ old = @('sail_sq_11', 'sail_mizzen'); new = @('sail_barinel', 'sail_barinel_mizzen') }            # Stage 1.95
    'crayer'   = @{ old = @('sail_sq_11', 'sail_mizzen'); new = @('sail_crayer', 'sail_crayer_mizzen') }              # Stage 1.96
    'balinger' = @{ old = @('sail_sq_11', 'sail_mizzen'); new = @('sail_balinger', 'sail_balinger_mizzen') }
    'barque'   = @{ old = @('sail_sq_11', 'sail_mizzen'); new = @('sail_barque', 'sail_barque_mizzen') }
    'pinasse'  = @{ old = @('sail_main', 'sail_fore');    new = @('sail_pinasse_main', 'sail_pinasse_fore') }
    'buss'     = @{ old = @('sail_sq_11');                new = @('sail_buss') }
    'caravel'  = @{ old = @('sail_main', 'sail_mizzen');  new = @('sail_lightCaravel_main', 'sail_lightCaravel_mizzen'); up = $true }      # Stage 1.97 (the light caravel's files lie one folder up)
    'caravelaRedonda' = @{ old = @('sail_sq_11', 'sail_sq_00', 'sail_main', 'sail_mizzen'); new = @('sail_caravelaRedonda', 'sail_caravelaRedonda_top', 'sail_caravelaRedonda_main', 'sail_caravelaRedonda_mizzen') }
    'naveLatina' = @{ old = @('sail_fore', 'sail_main', 'sail_mizzen'); new = @('sail_naveLatina_fore', 'sail_naveLatina_main', 'sail_naveLatina_mizzen') }
    'nau'      = @{ old = @('sail_sq_11', 'sail_sq_00', 'sail_mizzen'); new = @('sail_nau', 'sail_nau_top', 'sail_nau_mizzen') }      # Stage 1.98
    'bark' = @{ old = @('sail_sq_11', 'sail_sq_00', 'sail_mizzen'); new = @('sail_bark', 'sail_bark_top', 'sail_bark_mizzen') }      # Stage 1.99
    'nef' = @{ old = @('sail_sq_11', 'sail_sq_00', 'sail_mizzen'); new = @('sail_nef', 'sail_nef_top', 'sail_nef_mizzen') }
    'hulk' = @{ old = @('sail_sq_11', 'sail_sq_00', 'sail_mizzen'); new = @('sail_hulk', 'sail_hulk_top', 'sail_hulk_mizzen') }
    'cog' = @{ old = @('sail_sq_11'); new = @('sail_cog') }
    'marciliana' = @{ old = @('sail_sq_11', 'sail_sq_00', 'sail_mizzen'); new = @('sail_marciliana', 'sail_marciliana_top', 'sail_marciliana_mizzen') }
    'caramoussal' = @{ old = @('sail_sq_11', 'sail_sq_00', 'sail_mizzen'); new = @('sail_caramoussal', 'sail_caramoussal_top', 'sail_caramoussal_mizzen') }
    'galleon'  = @{ old = @('sail_sq_11', 'sail_sq_00', 'sail_mizzen', 'sail_bonaventure'); new = @('sail_galleon', 'sail_galleon_top', 'sail_galleon_mizzen', 'sail_galleon_bonaventure') }      # Stage 2.00
    'greatShip' = @{ old = @('sail_sq_11', 'sail_sq_00', 'sail_mizzen', 'sail_bonaventure'); new = @('sail_greatShip', 'sail_greatShip_top', 'sail_greatShip_mizzen', 'sail_greatShip_bonaventure') }      # Stage 2.01
    'carraque' = @{ old = @('sail_sq_11', 'sail_sq_00', 'sail_mizzen', 'sail_bonaventure'); new = @('sail_carraque', 'sail_carraque_top', 'sail_carraque_mizzen', 'sail_carraque_bonaventure') }
    'bergantim' = @{ old = @('sail_main'); new = @('sail_bergantim_main') }      # Stage 2.02
    'fusta' = @{ old = @('sail_main'); new = @('sail_fusta_main') }
    'fragata' = @{ old = @('sail_main'); new = @('sail_fragata_main') }
    'feluca' = @{ old = @('sail_main', 'sail_fore'); new = @('sail_feluca_main', 'sail_feluca_fore') }
    'caique' = @{ old = @('sail_main'); new = @('sail_caique_main') }
    'galiot' = @{ old = @('sail_main', 'sail_fore'); new = @('sail_galiot_main', 'sail_galiot_fore') }      # Stage 2.03
    'galley' = @{ old = @('sail_main', 'sail_fore'); new = @('sail_galley_main', 'sail_galley_fore') }
    'bastarda' = @{ old = @('sail_main', 'sail_fore'); new = @('sail_bastarda_main', 'sail_bastarda_fore') }
    'galeaGrossa' = @{ old = @('sail_main', 'sail_fore', 'sail_mizzen'); new = @('sail_galeaGrossa_main', 'sail_galeaGrossa_fore', 'sail_galeaGrossa_mizzen') }
    'tarida' = @{ old = @('sail_main', 'sail_fore'); new = @('sail_tarida_main', 'sail_tarida_fore') }
    'knarr' = @{ old = @('sail_sq_11'); new = @('sail_knarr') }      # Stage 2.04
    'birlinn' = @{ old = @('sail_sq_11'); new = @('sail_birlinn') }
    'koch' = @{ old = @('hull_kotsa', 'sail_hide'); new = @('sail_koch') }
    'lodya' = @{ old = @('hull_kotsa', 'sail_sq_11'); new = @('sail_lodya') }
    'ushkuy' = @{ old = @('sail_sq_11'); new = @('sail_ushkuy') }
    'shnyaka' = @{ old = @('sail_sq_11'); new = @('sail_shnyaka') }
    'skuta' = @{ old = @('sail_sq_11'); new = @('sail_skuta') }
    'femboring' = @{ old = @('sail_sq_11'); new = @('sail_femboring') }
    'itaomachip' = @{ old = @('sail_mat'); new = @('sail_itaomachip') }
    'sambuk' = @{ old = @('sail_main', 'sail_mizzen'); new = @('sail_sambuk_main', 'sail_sambuk_mizzen') }      # Stage 2.05
    'mtepe' = @{ old = @('sail_sq_11'); new = @('sail_mtepe') }
    'dhoni' = @{ old = @('sail_sq_11'); new = @('sail_dhoni') }
    'parao' = @{ old = @('sail_main'); new = @('sail_parao_main') }
    'djerm' = @{ old = @('sail_main', 'sail_mizzen'); new = @('sail_djerm_main', 'sail_djerm_mizzen') }
    'lancaran' = @{ old = @('sail_sq_11'); new = @('sail_lancaran') }      # Stage 2.06
    'jong' = @{ old = @('sail_sq_11'); new = @('sail_jong') }
    'ghe' = @{ old = @('sail_sq_11'); new = @('sail_ghe') }
    'korakora' = @{ old = @('sail_sq_11'); new = @('sail_korakora') }
    'karakoa' = @{ old = @('sail_sq_11'); new = @('sail_karakoa') }
    'balangay' = @{ old = @('sail_sq_11'); new = @('sail_balangay') }
    'wangkang' = @{ old = @('sail_junk_5', 'sail_junk_7', 'sail_sq_11'); new = @('sail_wangkang_6', 'sail_wangkang_7') }      # Stage 2.07
    'fuchuan' = @{ old = @('sail_junk_4', 'sail_junk_6', 'sail_junk_8'); new = @('sail_fuchuan_5', 'sail_fuchuan_7', 'sail_fuchuan_9') }
    'shachuan' = @{ old = @('sail_junk_4', 'sail_junk_6', 'sail_junk_7'); new = @('sail_shachuan_7', 'sail_shachuan_9') }
    'maengseon' = @{ old = @('sail_junk_5', 'sail_junk_6'); new = @('sail_maengseon_5', 'sail_maengseon_7') }      # Stage 2.08
    'jounseon' = @{ old = @('sail_junk_5', 'sail_junk_7'); new = @('sail_jounseon_6', 'sail_jounseon_8') }
    'kenminsen' = @{ old = @('sail_mat'); new = @('sail_kenminsen') }      # Stage 2.09
    'sekibune' = @{ old = @('sail_mat'); new = @('sail_sekibune') }
    'kobaya' = @{ old = @('sail_mat'); new = @('sail_kobaya') }
    'tongiaki' = @{ old = @('sail_main'); new = @('sail_tongiaki') }      # Stage 2.10
    'kaulua' = @{ old = @('sail_main'); new = @('sail_kaulua', 'skin_kaulua_a', 'skin_kaulua_i') }
    'proa' = @{ old = @('sail_main'); new = @('sail_proa') }
    'lakatoi' = @{ old = @('sail_fore', 'sail_main'); new = @('sail_lakatoi', 'skin_lakatoi_a', 'skin_lakatoi_i') }
    'wakataua' = @{ old = @('sail_main'); new = @('sail_wakataua', 'skin_wakataua_a', 'skin_wakataua_i') }
    'masawa' = @{ old = @('sail_main'); new = @('sail_masawa', 'skin_masawa_a', 'skin_masawa_i') }
    'balsa' = @{ old = @('sail_sq_11'); new = @('sail_balsa', 'skin_balsa_a') }
    'tomoko' = @{ old = @(); new = @('skin_tomoko_a', 'skin_tomoko_i') }      # Stage 2.11
    'tomol' = @{ old = @(); new = @() }
    'tluu' = @{ old = @(); new = @('skin_tluu_a', 'skin_tluu_i') }
    'acalli' = @{ old = @(); new = @('skin_acalli_a', 'skin_acalli_i') }
    'canoa' = @{ old = @(); new = @('skin_canoa_a', 'skin_canoa_i') }
    'chem' = @{ old = @(); new = @('skin_chem_a', 'skin_chem_i') }
    'twincanoe' = @{ old = @(); new = @('skin_twincanoe_a', 'skin_twincanoe_i') }
    'igara' = @{ old = @(); new = @('skin_igara_a', 'skin_igara_i') }
    'birchbark' = @{ old = @(); new = @('skin_birchbark_a', 'skin_birchbark_i') }
    'mishoon' = @{ old = @(); new = @('skin_mishoon_a', 'skin_mishoon_i') }
    'barkcanoe' = @{ old = @(); new = @('skin_barkcanoe_a', 'skin_barkcanoe_i') }
    'dalca' = @{ old = @(); new = @() }
    'wampo' = @{ old = @(); new = @('skin_wampo_a', 'skin_wampo_i') }
    'piragua' = @{ old = @(); new = @('skin_piragua_a', 'skin_piragua_i') }
    'rowboat' = @{ old = @('rb_inner', 'rb_oak', 'rb_paint', 'rb_tar'); new = @() }
    'tubeboat' = @{ old = @('rb_inner', 'rb_oak', 'rb_paint', 'rb_tar'); new = @() }
}

$repo = Split-Path -Parent $PSScriptRoot
$ships_dir = Join-Path $repo 'godot\assets\models\ships'
$bin = Join-Path $repo 'to be deleted'
if (-not (Test-Path -LiteralPath $ships_dir)) { Write-Host "Can't find $ships_dir - is this script still in the repository's tools folder?"; exit 1 }

$total = 0
foreach ($ship in $ships.Keys) {
    $dir = if ($ships[$ship].up) { Split-Path -Parent $ships_dir } else { $ships_dir }
    $need = @("$ship.glb") + (@('ship_timber', 'spar_pine') + $ships[$ship].new | ForEach-Object { "${ship}_$_.png"; "${ship}_${_}_n.png" })
    $missing = @($need | Where-Object { -not (Test-Path -LiteralPath (Join-Path $dir $_)) })
    if ($missing.Count -gt 0) { Write-Host "$ship : left alone, her new files are not all here ($($missing -join ', '))"; continue }
    $moved = 0
    foreach ($part in ($base + $ships[$ship].old)) {
        foreach ($name in "${ship}_$part.png", "${ship}_$part.png.import", "${ship}_${part}_n.png", "${ship}_${part}_n.png.import") {
            $file = Join-Path $dir $name
            if (-not (Test-Path -LiteralPath $file)) { continue }
            if (-not (Test-Path -LiteralPath $bin)) { New-Item -ItemType Directory -Path $bin | Out-Null }
            $ignore = Join-Path $bin '.gitignore'
            if (-not (Test-Path -LiteralPath $ignore)) { Set-Content -LiteralPath $ignore -Value '*' -Encoding Ascii }
            Move-Item -LiteralPath $file -Destination (Join-Path $bin $name) -Force
            Write-Host "  moved $name"
            $moved++
        }
    }
    if ($moved -eq 0) { Write-Host "$ship : nothing to move" } else { Write-Host "$ship : $moved files moved" }
    $total += $moved
}
Write-Host ''
if ($total -eq 0) { Write-Host 'Nothing to move: the ship folders are tidy.' } else { Write-Host "$total files are now in $bin. Delete that folder whenever you like." }
