import { TBase, TIface, TGen, TMixin } from './tbase'
import * as tns from './tns'
export class TA extends TBase {}
export class TB extends tns.TNsBase {}
export class TC extends TBase<number> implements TIface, TGen<string> {}
export class TD implements tns.TNsIface {}
export class TE extends TMixin(TBase) {}
export const TK = class extends TBase {}
export class TF implements TIface, /* a note */ TGen<number> {}
export interface TII extends TIface, TGen<number> {}
export abstract class TG extends TBase {}
export namespace TSpace { export class TIn extends TBase {} }
