export const RIDE_ID: string = 'ride_plan';
export const RIDE_CATALOG: string = 'urn:arkgenie:ride:1.0';
export const RIDE_LABELS: string[] = ['湖边栈道', '观鸟台', '湖心亭', '绿道南门'];
const DISTANCES: number[] = [6, 8, 5, 7];
const BREAKS: number[] = [10, 0, 20, 0];

export class RideOptions {
  speed: number = 12;
  rest: boolean = true;
  accepted: boolean = false;
}

export interface RideLeg {
  name: string;
  distance: string;
  duration: string;
  eta: string;
}

export interface RidePlan {
  eta: string;
  rows: RideLeg[];
  ridingMinutes: number;
  restMinutes: number;
  status: string;
}

function arrival(minutes: number): string {
  return String(9 + Math.floor(minutes / 60)).padStart(2, '0') + ':' + String(minutes % 60).padStart(2, '0');
}

// Round elapsed time at each stop once. Both the chart and the list
// use differences of these values, so the segments always add up.
function elapsedMinutes(speed: number): number[] {
  let distance = 0;
  return DISTANCES.map((leg: number) => {
    distance += leg;
    return Math.round(distance * 60 / speed);
  });
}

export function ridePlan(speed: number, rest: boolean): RidePlan {
  if (!Number.isInteger(speed) || speed < 10 || speed > 20) { throw new Error('时速应在 10 到 20 之间'); }
  const elapsed = elapsedMinutes(speed);
  let riding = 0;
  let pause = 0;
  const rows: RideLeg[] = [];
  for (let index = 0; index < DISTANCES.length; index++) {
    const minutes = elapsed[index];
    rows.push({
      name: RIDE_LABELS[index], distance: DISTANCES[index] + ' km',
      duration: (minutes - riding) + ' 分', eta: arrival(minutes + pause)
    });
    riding = minutes;
    if (rest) { pause += BREAKS[index]; }
  }
  return {
    eta: arrival(riding + pause), rows, ridingMinutes: riding, restMinutes: pause, status: '待确认'
  };
}

/** Only the four legs of the built-in route may be plotted. */
export function rideSeries(kind: string, speed: Object): number[] {
  if (!['bar', 'line', 'donut'].includes(kind) || typeof speed !== 'number' ||
    !Number.isInteger(speed) || speed < 10 || speed > 20) { return []; }
  const elapsed = elapsedMinutes(speed);
  return kind === 'line' ? elapsed :
    elapsed.map((minutes: number, i: number) => minutes - (i === 0 ? 0 : elapsed[i - 1]));
}
