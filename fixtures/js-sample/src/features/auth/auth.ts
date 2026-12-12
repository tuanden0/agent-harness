import { normalize } from "../../internal/text.ts";

export function valid(user: string, password: string): boolean {
  return normalize(user) !== "" && password !== "";
}
