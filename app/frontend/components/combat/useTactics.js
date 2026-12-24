import { useEffect, useMemo, useState } from "react"
import { combatUrls, sendJson } from "../../lib/combatRequests"
import { cellKey, SHAPES, toCell, touchedTokens } from "../../lib/zoneShapes"
import { useAim } from "./zones/useAim"

// Waits for the messages that follow one another (a move sends several) and
// for the pointer to rest, before asking the server again.
const SETTLE_MS = 60

const isDirectional = (weapon) => SHAPES[weapon?.area_shape]?.anchor === "origin"

// Pawns and creatures as the boards of attacks draw them: one list, a kind and
// a name each.
export function boardTokens(tokens, creatureTokens) {
  return [
    ...tokens.map((token) => ({ id: `character-${token.id}`, tokenId: token.id, name: token.label, kind: "player", mine: token.mine === true, x: token.x, y: token.y })),
    ...creatureTokens.map((token) => ({ id: `creature-${token.id}`, creatureId: token.id, name: token.label, kind: "hostile", mine: false, x: token.x, y: token.y })),
  ]
}

// The fighter whose options are shown: for the game master the current one; for
// a player his own character, during its turn or the placement phase.
//   { participantId, placement, remaining, token }  or null
function actingFighter({ role, combat, me, pawns, characters }) {
  if (!combat) return null
  const placement = combat.phase === "placement"
  const current = combat.participants.find((participant) => participant.current)
  if (role === "gm") {
    if (!current) return null
    const tokenId = characters.find((character) => character.id === current.character_id)?.token_id
    const token = pawns.find((pawn) => (current.creature_token_id ? pawn.creatureId === current.creature_token_id : tokenId && pawn.tokenId === tokenId))
    return token ? { participantId: current.id, placement, remaining: current.movement?.remaining, token } : null
  }
  if (!me || !(placement || current?.id === me.participant_id)) return null
  const token = pawns.find((pawn) => pawn.mine)
  return token ? { participantId: me.participant_id, placement, remaining: me.movement.remaining, token } : null
}

// Reads +url+ again whenever +key+ changes, the last request winning. Returns
// { data, fresh }: the previous answer stays shown while a new one is on its way
// (fresh: false), as long as +subject+ is the same; null url: nothing is asked.
function useServerRead(url, key, subject, onError) {
  const [answer, setAnswer] = useState({ key: null, subject: null, data: null })
  useEffect(() => {
    if (!url) return undefined
    let stale = false
    const timer = setTimeout(async () => {
      const result = await sendJson("GET", url)
      if (stale) return
      setAnswer({ key, subject, data: result.ok ? result.data : null })
      if (!result.ok && result.reason) onError(result.reason)
    }, SETTLE_MS)
    return () => {
      stale = true
      clearTimeout(timer)
    }
  }, [url, key, subject, onError])
  const shown = Boolean(url) && answer.subject === subject
  return { data: shown ? answer.data : null, fresh: shown && answer.key === key }
}

// Everything the server tells about the turn of the acting fighter: cells it
// reaches, weapons, range and targets of the chosen one, effect of the aim.
// The browser only asks, and draws what it gets.
export function useTactics({ partyId, role, combat, me, map, tokens, creatureTokens, characters, enabled, onError }) {
  const urls = useMemo(() => combatUrls(partyId), [partyId])
  const pawns = useMemo(() => boardTokens(tokens, creatureTokens), [tokens, creatureTokens])
  const fighter = enabled && map ? actingFighter({ role, combat, me, pawns, characters }) : null
  const aiming = fighter !== null && !fighter.placement
  const [weaponId, setWeaponId] = useState(null)

  // The answers depend on every position and on what the fog shows.
  const [revision, setRevision] = useState({ map, count: 0 })
  if (revision.map !== map) setRevision({ map, count: revision.count + 1 })
  const scene = fighter && [fighter.participantId, fighter.placement, fighter.remaining, revision.count, ...pawns.map((pawn) => `${pawn.id}@${cellKey(pawn)}`)].join("|")

  // Who stands where: what makes a previous answer worth showing meanwhile.
  const stand = fighter && `${fighter.participantId}|${fighter.placement}|${cellKey(fighter.token)}`

  const reach = useServerRead(fighter ? urls.reachableCells : null, scene, stand, onError).data
  const weapons = useServerRead(enabled && combat && (role === "gm" || me) ? urls.weapons : null, `${fighter?.participantId}`, "weapons", onError).data?.weapons
  const weapon = (aiming && weapons?.find((entry) => entry.id === weaponId)) || null
  const targeting = useServerRead(weapon ? urls.targeting(weapon.id) : null, `${scene}|${weapon?.id}`, `${stand}|${weapon?.id}`, onError).data

  const directional = isDirectional(weapon)
  const origin = fighter?.token ?? null
  const aim = useAim({ origin, map, directional, initial: { aim: null, direction: "e" } })
  const range = useMemo(() => targeting?.cells.map(toCell) ?? null, [targeting])
  const targets = useMemo(() => (range ? targetPawns(targeting.targets, combat, pawns, range) : []), [range, targeting, combat, pawns])
  const inRange = directional || Boolean(aim.aim && range?.some((cell) => cellKey(cell) === cellKey(aim.aim)))

  const place = weapon && (directional ? { direction: aim.direction } : aim.aim && { x: aim.aim.x, y: aim.aim.y })
  const effect = useServerRead(weapon?.area_shape && place && range && inRange ? urls.area(weapon.id, place) : null, `${scene}|${JSON.stringify([weapon?.id, place])}`, `${stand}|${weapon?.id}`, onError)
  const area = effect.data
  const cells = useMemo(() => {
    if (area) return area.cells.map(toCell)
    return weapon && !weapon.area_shape && inRange && aim.aim ? [aim.aim] : []
  }, [area, weapon, inRange, aim.aim])

  const chooseWeapon = (id) => {
    setWeaponId(id)
    if (origin) aim.reset({ x: origin.x, y: origin.y })
  }

  // The aim goes to the first possible target as soon as the server names it.
  const [proposed, setProposed] = useState(null)
  if (targeting && weapon && proposed !== targeting) {
    setProposed(targeting)
    if (!aim.fixed && !directional && targets.length > 0) aim.reset({ x: targets[0].x, y: targets[0].y })
  }

  const showAim = () => sendJson("POST", urls.aim, { armory_id: weapon.id, ...place })
  return {
    pawns, fighter, aiming, weapons, weapon, chooseWeapon, directional, aim, range, targets, inRange, cells, showAim,
    reach: useMemo(() => reach?.cells.map(toCell) ?? [], [reach]),
    ready: Boolean(range && (!weapon?.area_shape || effect.fresh || !inRange)),
    touched: useMemo(() => touchedTokens(pawns, cells), [pawns, cells]),
  }
}

// Pawns of the possible targets (participant ids). The table projection gives a
// player the name and the kind of a participant only: they name its pawn, which
// stands within range.
function targetPawns(ids, combat, pawns, range) {
  const within = new Set(range.map(cellKey))
  const near = pawns.filter((pawn) => within.has(cellKey(pawn)))
  return (combat?.participants ?? []).filter(({ id }) => ids.includes(id)).flatMap((participant) => {
    const pawn = participant.creature_token_id
      ? near.find((entry) => entry.creatureId === participant.creature_token_id)
      : near.find((entry) => entry.kind === participant.kind && entry.name === participant.name)
    return pawn ? [{ ...pawn, participantId: participant.id }] : []
  })
}
