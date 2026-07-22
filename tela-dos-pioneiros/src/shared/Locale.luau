--!strict
-- Traduções do jogo. O idioma é escolhido pelo LocaleId do jogador:
-- "pt-br" (e variantes "pt-*") mostram português; qualquer outro, inglês.
--
-- Para adicionar um novo idioma no futuro, acrescente o código dele nas
-- entradas de STRINGS (ex.: es = "...") e trate-o em Locale.languageFor.

local Locale = {}

export type Lang = "pt" | "en"

local STRINGS: { [string]: { [string]: string } } = {
	-- Menu
	menu_tagline = { pt = "UM PIXEL POR VEZ", en = "ONE PIXEL AT A TIME" },
	enter = { pt = "Entrar", en = "Enter" },
	coming_soon = { pt = "Em breve", en = "Coming soon" },
	card_stats = { pt = "%s pixels  ·  1 Robux cada", en = "%s pixels  ·  1 Robux each" },

	-- HUD da tela
	back = { pt = "←  Voltar", en = "←  Back" },
	loading_pixels = { pt = "carregando pixels...", en = "loading pixels..." },
	sold_counter = { pt = "%s de %s pixels vendidos", en = "%s of %s pixels sold" },
	click_pixel_info = {
		pt = "Clique em um pixel da tela para selecionar",
		en = "Click a pixel on the canvas to select it",
	},
	select_pixel = { pt = "Selecione um pixel", en = "Select a pixel" },
	pixel_at = { pt = "Pixel (%d, %d)", en = "Pixel (%d, %d)" },
	has_owner_suffix = { pt = "  ·  já tem dono", en = "  ·  already owned" },
	pixel_taken_button = { pt = "Pixel ocupado", en = "Pixel taken" },
	repaint_free = { pt = "Repintar (grátis)", en = "Repaint (free)" },
	use_credit = { pt = "Usar crédito", en = "Use credit" },
	buy_one_robux = { pt = "Comprar  ·  1 Robux", en = "Buy  ·  1 Robux" },
	credits_stored = { pt = "Créditos guardados: %d", en = "Stored credits: %d" },

	-- Mensagens enviadas pelo servidor (PaintResult manda a chave e cada
	-- cliente traduz para o próprio idioma)
	msg_loading = {
		pt = "A tela ainda está carregando, aguarde um instante.",
		en = "The canvas is still loading, hold on a moment.",
	},
	msg_product_not_configured = {
		pt = "O produto de 1 Robux ainda não foi configurado (Config.PIXEL_PRODUCT_ID).",
		en = "The 1 Robux product has not been configured yet (Config.PIXEL_PRODUCT_ID).",
	},
	msg_pixel_sniped = {
		pt = "Esse pixel acabou de ser comprado por outra pessoa. Seu crédito foi guardado — escolha outro pixel!",
		en = "That pixel was just bought by someone else. Your credit is saved — pick another pixel!",
	},
	msg_commit_failed_credit = {
		pt = "Não foi possível gravar o pixel agora. Seu crédito está guardado, tente de novo.",
		en = "The pixel could not be saved right now. Your credit is safe, try again.",
	},
	msg_bought = {
		pt = "Pixel comprado! Você é um pioneiro. ✦",
		en = "Pixel bought! You are a pioneer. ✦",
	},
	msg_repainted = { pt = "Pixel repintado.", en = "Pixel repainted." },
	msg_repaint_failed = {
		pt = "Não foi possível repintar agora, tente de novo.",
		en = "Could not repaint right now, try again.",
	},
	msg_pixel_owned = {
		pt = "Esse pixel já tem dono. Escolha um pixel livre!",
		en = "That pixel already has an owner. Pick a free one!",
	},
	msg_commit_failed = {
		pt = "Não foi possível gravar o pixel agora, tente de novo.",
		en = "Could not save the pixel right now, try again.",
	},
}

function Locale.languageFor(localeId: string): Lang
	return if localeId:lower():sub(1, 2) == "pt" then "pt" else "en"
end

-- Retorna uma função T(chave, ...) que devolve o texto no idioma escolhido.
-- Os "..." são interpolados com string.format (%s, %d).
function Locale.translator(lang: Lang): (key: string, ...any) -> string
	return function(key: string, ...): string
		local entry = STRINGS[key]
		if not entry then
			return key
		end
		local template = entry[lang] or entry.en or key
		if select("#", ...) > 0 then
			return string.format(template, ...)
		end
		return template
	end
end

-- Escolhe um texto de uma tabela { pt = "...", en = "..." } (usado para os
-- nomes e descrições das telas no Config).
function Locale.pick(map: { [string]: string }, lang: Lang): string
	return map[lang] or map.en or map.pt or ""
end

return Locale
