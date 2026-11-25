import { createContext, useContext } from 'react'

export type Translate = (english: string, chinese: string) => string
export const Language = createContext<Translate>((english) => english)
export const useT = () => useContext(Language)
