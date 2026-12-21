import { JBase, JMixin } from './jbase'
import * as jns from './jns'
export class JA extends JBase {}
export class JB extends jns.JNsBase {}
export class JE extends JMixin(JBase) {}
export const JK = class extends JBase {}
export class JF extends /* a note */ JBase {}
export const JN = class JNamed extends jns.JNsBase {}
export default class extends JBase {}
