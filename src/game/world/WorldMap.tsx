import { Terrain } from './Terrain'
import { Water } from './Water'
import { Vegetation } from './Vegetation'
import { RoadNetwork } from './RoadNetwork'
import { TownRegion } from './TownRegion'
import { BeachRegion } from './BeachRegion'
import { HarborRegion } from './HarborRegion'
import { AttractionsRegion } from './AttractionsRegion'
import { Buildings } from './Buildings'
import { BayRegion } from './BayRegion'

export function WorldMap() {
  return <group>
    <Water />
    <Terrain />
    <RoadNetwork />
    <Vegetation />
    <Buildings />
    <TownRegion />
    <BeachRegion />
    <HarborRegion />
    <BayRegion />
    <AttractionsRegion />
  </group>
}

