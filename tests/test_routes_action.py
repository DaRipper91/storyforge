"""Regression tests for /api/action/grid requests that used to return HTTP 500."""
from __future__ import annotations

from storyforge.core.models import (
    AbilityScores, CharacterSheet, Coord, EvolutionaryState, PredatorRole, Race, TurnPhase,
)
from storyforge.main import app


def _place_rook(x: int, y: int) -> None:
    state = app.state.state_manager.current
    state.phase = TurnPhase.EXPLORATION
    state.characters["rook"] = CharacterSheet(
        id="rook", name="Rook", player="Test", race=Race.VEILBORN,
        evolution_state=EvolutionaryState.PHANTOM, predator_role=PredatorRole.STALKER,
        hp_current=12, hp_max=12,
        abilities=AbilityScores(STR=15, DEX=14, CON=13, INT=12, WIS=10, CHA=8),
        position=Coord(x=x, y=y),
    )


async def _interact(client, actor: str, x: int, y: int):
    return await client.post("/api/action/grid", json={
        "actor_id": actor, "type": "interact", "target": {"x": x, "y": y}})


async def test_interact_with_nothing(client):
    _place_rook(1, 1)
    r = await _interact(client, "rook", 1, 1)
    assert r.status_code == 200
    assert r.json()["narrative"] == "Rook finds nothing of interest there."


async def test_interact_with_enemy(client):
    state = app.state.state_manager.current
    room, index = next(
        (room, i)
        for room in state.rooms.values()
        for i, cell in enumerate(room.cells)
        if cell.occupant_id in state.enemies and state.enemies[cell.occupant_id].alive)
    state.current_room_id = room.id
    x, y = index % room.width, index // room.width
    _place_rook(x, y)
    r = await _interact(client, "rook", x, y)
    assert r.status_code == 200, r.text
    assert r.json()["encounter"]["type"] == "enemy_encounter"


async def test_unknown_actor(client):
    _place_rook(1, 1)
    r = await _interact(client, "nobody", 1, 1)
    assert r.status_code == 400
    assert r.json()["detail"] == "unknown character: nobody"
