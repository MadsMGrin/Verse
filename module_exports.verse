# Exposes all category submodules as <public> when this repository is dropped
# as a subfolder into a UEFN project's Content/ directory.

combat_and_abilities<public> := module{}
core_utilities<public> := module{}
economy_and_progression<public> := module:
    persistence<public> := module{}
game_flow_and_rounds<public> := module{}
players_and_lifecycle<public> := module{}
props_and_companions<public> := module{}
starters<public> := module{}
ui_hud<public> := module{}
world_and_interactions<public> := module{}
