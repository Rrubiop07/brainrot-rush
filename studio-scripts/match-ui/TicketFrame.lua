-- Claude (Nov 21 2026, ticket fix brief): the shared ticket shape for RUN OVER, YOU'RE DOWN and TEAM WIPED.
-- One transparent nine-sliced image (UI_ticket_frame.png): the top half of a ticket with a stepped corner, a round
-- notch cut into each side at the bottom, a bold dark-teal outer line, a narrow cream gap and a thin teal inner line
-- that follow the whole outline. The bottom half is the same image turned 180 degrees. The notches sit in the
-- slice corners, so they stay round at any card size, and they are see-through: the game shows through them.
--   local frame = TicketFrame.new(parent, w, h)  -- a transparent Frame of that size holding the two halves
--   TicketFrame.BORDER    -- distance from the card edge to just inside the inner line
--   TicketFrame.NOTCH     -- how far the notch (with its border) reaches in from each side at mid height
-- Studio location: StarterPlayer.StarterPlayerScripts.Client.UI.TicketFrame (ModuleScript)
local TicketFrame = {}

TicketFrame.IMAGE = "rbxassetid://119086517560897"
TicketFrame.BORDER = 12 -- 6 outer + 3.5 gap + 2.5 inner (image is drawn at 2x, SliceScale 0.5)
TicketFrame.NOTCH = 28 + 12
local SLICE = Rect.new(100, 60, 200, 100) -- image pixels (300 x 200): corners hold the step and the notch

function TicketFrame.new(parent: Instance, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = "Ticket"
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = parent
	for i, name in { "Top", "Bottom" } do
		local half = Instance.new("ImageLabel")
		half.Name = name
		half.BackgroundTransparency = 1
		half.Image = TicketFrame.IMAGE
		half.ScaleType = Enum.ScaleType.Slice
		half.SliceCenter = SLICE
		half.SliceScale = 0.5
		half.Size = UDim2.new(1, 0, 0.5, 0)
		half.Position = UDim2.fromScale(0, (i - 1) * 0.5)
		half.Rotation = if i == 2 then 180 else 0
		half.ZIndex = 1 -- drawn first among its siblings, so the card content sits on top of it
		half.Parent = f
	end
	return f
end

return TicketFrame
