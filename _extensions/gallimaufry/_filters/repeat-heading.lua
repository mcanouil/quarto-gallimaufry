--- Repeat Heading - Filter Module
--- @module "repeat-heading"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @version 0.1.0
--- @brief Repeat heading chains across `---` slides in reveal.js.
--- @description In reveal.js presentations, a `---` separator creates a new
---   slide without a heading. This filter replaces each `HorizontalRule`
---   with clones of the heading chain from the most recent slide.
---
---   When `---` is followed by a heading, only parent headings above that
---   level are repeated. When followed by non-heading content, the entire
---   heading chain is repeated. Accounts for `shift-heading-level-by` by
---   detecting the actual slide-level heading in the pre-shift AST.

local M = {}

local engine = require(quarto.utils.resolve_path('_vendor/quarto-lua-modules/engine.lua'):gsub('%.lua$', ''))

--- Whether a block is a section Div. Quarto 2 splits the document into these
--- before `post-quarto`.
--- @param block pandoc.Block|nil
--- @return boolean
local function is_section(block)
  return block ~= nil and block.t == 'Div' and block.classes:includes('section')
end

--- Give the block that a section Div starts with, or the block itself.
--- @param block pandoc.Block|nil
--- @return pandoc.Block|nil
local function first_block(block)
  while is_section(block) do
    block = block.content[1]
  end
  return block
end

--- Whether the document is split into one section Div for each slide. Quarto 2
--- does this in Reveal.js, and a `---` then leaves no rule behind it.
--- @param blocks pandoc.Blocks
--- @return boolean
local function is_split_into_slides(blocks)
  if not quarto.doc.is_format('revealjs') or #blocks == 0 then
    return false
  end
  for _, block in ipairs(blocks) do
    if not is_section(block) then
      return false
    end
  end
  return true
end

--- Find the lowest heading level, through the section Divs. The title slide is
--- left out, because its heading is the document title.
--- @param blocks pandoc.Blocks
--- @return integer|nil
local function lowest_level(blocks)
  local lowest = nil
  for _, block in ipairs(blocks) do
    local level = nil
    if block.t == 'Header' then
      level = block.level
    elseif is_section(block) and not block.classes:includes('title-slide') then
      level = lowest_level(block.content)
    end
    if level and (not lowest or level < lowest) then
      lowest = level
    end
  end
  return lowest
end

--- Detect the pre-shift heading level that corresponds to the slide level.
--- With `shift-heading-level-by`, Pandoc shifts heading levels AFTER filters,
--- so the AST still has the original (pre-shift) levels.
--- @param blocks pandoc.Blocks
--- @param meta pandoc.Meta The document metadata, for the slide level in Quarto 2
--- @return integer
function M.detect_slide_level(blocks, meta)
  local slide_level = engine.slide_level(meta)
  local min_level = lowest_level(blocks)
  if not min_level then
    return slide_level
  end
  if min_level >= slide_level then
    return min_level + 1
  end
  return slide_level
end

--- Replace each HorizontalRule with clones of the current heading chain.
--- Where Quarto 2 has already split the slides, a section Div with no
--- identifier stands for a slide that a `---` started.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc
function M.process_pandoc(doc)
  local slide_level = M.detect_slide_level(doc.blocks, doc.meta)
  local split = is_split_into_slides(doc.blocks)
  local chain = {}
  local at_slide_start = false

  --- Add clones of the headings that are above the heading of the next block.
  --- @param result pandoc.Blocks
  --- @param next_block pandoc.Block|nil
  local function repeat_chain(result, next_block)
    local next_is_header = next_block and next_block.t == 'Header'
    local new_chain = {}
    for _, h in ipairs(chain) do
      if not next_is_header or h.level < next_block.level then
        local clone = h:clone()
        clone.identifier = ''
        -- Quarto 2 turns a footnote into a Span with an identifier before this
        -- filter runs. A second copy of it would repeat that identifier.
        clone = clone:walk({
          Span = function(span)
            if span.identifier:match('^fnref%d+$') then
              return {}
            end
          end,
        })
        result:insert(clone)
        table.insert(new_chain, clone)
      end
    end
    chain = new_chain
    at_slide_start = true
  end

  --- @param blocks pandoc.Blocks
  --- @param starts_after_rule boolean Whether a `---` started these blocks
  --- @param following pandoc.Block|nil The block that comes after these blocks
  --- @return pandoc.Blocks
  local function walk(blocks, starts_after_rule, following)
    local result = pandoc.Blocks({})
    if starts_after_rule and #chain > 0 then
      repeat_chain(result, blocks[1])
    end
    for i, block in ipairs(blocks) do
      local next_block = blocks[i + 1] or following
      if block.t == 'Header' and block.level < slide_level then
        -- A new part ends the chain of the previous one.
        chain = {}
        at_slide_start = false
        result:insert(block)
      elseif block.t == 'Header' and block.level == slide_level then
        chain = { block }
        at_slide_start = true
        result:insert(block)
      elseif at_slide_start and block.t == 'Header' then
        table.insert(chain, block)
        result:insert(block)
      elseif block.t == 'HorizontalRule' and #chain > 0 then
        repeat_chain(result, first_block(next_block))
      elseif is_section(block) then
        local first = block.content[1]
        local after_rule = split and block.identifier == '' and not is_section(first)
            and not (first and first.t == 'Header' and first.level < slide_level)
        block.content = walk(block.content, after_rule, next_block)
        result:insert(block)
      else
        at_slide_start = false
        result:insert(block)
      end
    end
    return result
  end

  doc.blocks = walk(doc.blocks, false, nil)
  return doc
end

--- Filter tables for the gallimaufry orchestrator.
M.filters = {
  Pandoc = M.process_pandoc,
}

return M
