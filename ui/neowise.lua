return (function()
return function(studioMenu, engine)
	local u = studioMenu.library()
	local colors = {
		background = u.base,
		inspector = u.raised,
		button_background = u.field,
		accent = u.selected,
		text = u.copy,
		text_hover = u.white,
		text_title = u.copy,
		text_secondary = u.quiet,
		text_dim = u.white,
		separator = u.line,
		hairline = u.subline,
		switch_off = u.off,
		switch_knob_off = u.quiet,
	}
	for name, color in pairs(colors) do
		engine.theme[name] = color
	end
	engine.fonts.Inter_Regular = u.fonts.body
	engine.fonts.Inter_Medium = u.fonts.medium
	engine.fonts.Inter_SemiBold = u.fonts.strong
	engine.fonts.Inter_Bold = u.fonts.heading

	local function createSkin(pending)
		local skin = {}
		skin.sectionGrid = studioMenu.sectionGrid
		skin.packSections = studioMenu.packSections
		skin.desktop = u.desktop

		function skin.section(frame, header, scale, collapsible)
			frame.BackgroundColor3 = u.raised
			frame.BackgroundTransparency = 0
			header.BackgroundColor3 = u.header
			header.BackgroundTransparency = 0
			header.AutoButtonColor = false
			u.corner(frame, 7 * scale)
			u.corner(header, 7 * scale)
			local edge = u.frame(header, "LowerEdge", u.header)
			edge.ZIndex = header.ZIndex
			edge.Size = UDim2.new(1, 0, 0, 7 * scale)
			edge.Position = UDim2.new(0, 0, 1, -7 * scale)
			frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
				edge.Visible = frame.AbsoluteSize.Y > header.AbsoluteSize.Y + 1
			end)
			header:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
				edge.BackgroundColor3 = header.BackgroundColor3
			end)
			if collapsible then
				header.MouseEnter:Connect(function()
					if u.pointerHover() then
						u.animate(header, "Surface", 0.10, { BackgroundColor3 = u.header:Lerp(u.white, 0.045) })
					end
				end)
				header.MouseLeave:Connect(function()
					u.animate(header, "Surface", 0.12, { BackgroundColor3 = u.header })
				end)
			end
		end

		function skin.capture(control, kind, label, data)
			if kind then
				pending[#pending + 1] = { control = control, kind = kind:lower(), label = label, data = data }
			end
		end
		return skin
	end

	local function mountControl(C, drawing, entry, optionIcon, touch)
		local control, kind, data = entry.control, entry.kind, entry.data
		local row = control.frame
		local label = control.title
		local childCaption = entry.label:match("^%s*∟%s*(.+)$")
		local caption = engine.formatCaption(childCaption or entry.label)
		local area = row
		local layout, update
		local set = control.SetValue
		local function change(value)
			set(control, value)
		end
		if kind == "toggle" then
			control.toggle.Visible = false
			layout, update = C.toggle(row, control.value == true, change)
		elseif kind == "slider" then
			control.slider.Visible = false
			if not touch then
				row.Size = UDim2.new(row.Size.X.Scale, row.Size.X.Offset, 0, C.desktopSliderHeight)
			end
			label = drawing.text(row, "Label", caption, touch and 13 or drawing.desktop.bodyText, drawing.copy)
			layout, update = C.slider(row, control.value, {
				data.min or 0,
				data.max or 1,
				precise = data.precise == true,
				suffix = data.suffix,
			}, change)
		elseif kind == "dropdown" or kind == "multidropdown" then
			local multiple = kind == "multidropdown"
			area = control.dropdown.Parent
			control.dropdown.Visible = false
			control.listContainer.Visible = false
			layout, update = C.select(
				area,
				control.value or (multiple and {} or ""),
				data.options or {},
				multiple,
				change,
				optionIcon
			)
		elseif kind == "button" then
			control.button.Visible = false
			layout = C.action(row, engine.formatCaption(data.text or "Click"), function()
				control:Fire()
			end)
		elseif kind == "textbox" and not touch then
			layout = C.textbox(control.textbox)
		else
			return
		end
		if update then
			function control:SetValue(value)
				set(self, value)
				update(self.value)
			end
		end
		local dependency
		if childCaption and label then
			dependency = drawing.icon(area, "Dependency", 0, 0, drawing.quiet)
			dependency.ZIndex = row.ZIndex
			for _, stroke in ipairs(dependency:GetChildren()) do
				stroke.ZIndex = dependency.ZIndex
			end
		end
		local inset = dependency and (touch and 20 or 24) or 0
		if label then
			label.Text = caption
			label.AnchorPoint = Vector2.zero
			label.Position = UDim2.fromOffset(inset, 0)
			label.AutomaticSize = Enum.AutomaticSize.None
			label.TextScaled = false
			label.TextWrapped = not touch and kind ~= "slider"
			label.TextTruncate = Enum.TextTruncate.AtEnd
		end
		local function resize()
			local size = area.AbsoluteSize
			if size.X <= 0 or size.Y <= 0 then
				return
			end
			local used, labelHeight = layout(size.X, 0, size.Y, size.X)
			if dependency then
				dependency.Position = UDim2.fromOffset(touch and 2 or 4, ((labelHeight or size.Y) - 16) / 2)
			end
			if label then
				local labelWidth = labelHeight and used or size.X - used - 8
				label.Size = UDim2.fromOffset(math.max(1, labelWidth - inset), labelHeight or size.Y)
			end
		end
		area:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
		resize()
	end

	local function new(name, version, scale)
		local pending = {}
		local ui = engine.new(name, version, scale, createSkin(pending))
		ui.StudioMenu = true

		function ui:MountStudioMenu(manager, tabs, entries, groups)
			local map, icons, index = {}, {}, {}
			local nav = { "Menu" }
			local listed = {}
			for _, tab in ipairs(tabs) do
				local page = tab._atlasName
				map[page] = tab
				if tab.button.Visible and page ~= "Search" then
					nav[#nav + 1] = page
					listed[page] = true
					icons[page] = tab.button.Icon.Image
					index[#index + 1] = studioMenu.searchItem(page, nil, engine.formatCaption(page))
				end
			end
			local navigation = { nav }
			if not self.Touch then
				navigation = {}
				for _, group in ipairs(groups) do
					local visible = { group[1] }
					for i = 2, #group do
						local page = group[i]
						if listed[page] then
							visible[#visible + 1] = page
							listed[page] = nil
						end
					end
					if #visible > 1 then
						navigation[#navigation + 1] = visible
					end
				end
				local other = { "Menu" }
				for i = 2, #nav do
					if listed[nav[i]] then
						other[#other + 1] = nav[i]
					end
				end
				if #other > 1 then
					navigation[#navigation + 1] = other
				end
			end
			for _, result in ipairs(entries) do
				index[#index + 1] = studioMenu.searchItem(
					result.tab._atlasName,
					engine.formatCaption(result.sectionName),
					engine.formatCaption(result.label:match("^%s*∟%s*(.+)$") or result.label),
					result,
					function()
						return result.sector.frame.Visible and result.frame.Visible
					end
				)
			end

			local gui, showPage
			local categories = self.categories
			local function close()
				self:SetVisible(false)
			end
			studioMenu.mount(self.userinterface.Parent, close, {
				startPage = "Home",
				formatCaption = engine.formatCaption,
				touch = self.Touch,
				launcherIcon = self.mobileToggle.Icon.Image,
				toggle = function()
					self:SetVisible(not self.container.Visible)
				end,
				navigation = navigation,
				icons = icons,
				index = index,
				rememberBounds = function(bounds)
					manager:rememberMenuLayout("window", bounds)
				end,
				attach = function(root, window, controls, drawing, setVisible, selectPage, restoreBounds)
					gui, showPage = root, selectPage
					gui.Name = "NeowiseV2"
					self.RestoreStudioBounds = function(_, bounds)
						restoreBounds(bounds)
					end
					self:AttachStudioMenu(window)
					categories.AnchorPoint = Vector2.zero
					for _, tab in ipairs(tabs) do
						if tab.RefreshSectionGrid then
							tab:RefreshSectionGrid()
						end
					end
					local function optionIcon(value)
						return manager:GetOptionIcon(value)
					end
					for _, entry in ipairs(pending) do
						mountControl(controls, drawing, entry, optionIcon, self.Touch)
					end
					table.clear(pending)
					local function syncVisibility()
						setVisible(self.container.Visible)
					end
					self.container:GetPropertyChangedSignal("Visible"):Connect(syncVisibility)
					syncVisibility()
					self.userinterface.Destroying:Connect(function()
						gui:Destroy()
					end)
				end,
				layout = function(x, y, w, h)
					categories.Position = UDim2.fromOffset(x, y)
					categories.Size = UDim2.fromOffset(w, h)
				end,
				showContent = function(visible)
					categories.Visible = visible
				end,
				open = function(page, item)
					if item and item.result then
						manager:jumpToSearchResult(item.result)
					else
						map[page]:Show()
						manager:rememberMenuLayout("tab", page)
					end
				end,
			})
			self.SyncStudioPage = function(_, tab)
				showPage(tab._atlasName)
			end
		end
		return ui
	end

	return setmetatable({
		new = new,
		MountLoading = function(parent)
			if engine.gs.RunService:IsStudio() then
				parent = engine.gs.Players.LocalPlayer:WaitForChild("PlayerGui")
			end
			return studioMenu.loading(parent)
		end,
	}, { __index = engine })
end

end)()((function()
local Library = (function()
	local GuiService = game:GetService("GuiService")
	local UIS = game:GetService("UserInputService")
	local TweenService = game:GetService("TweenService")
	local L = {}
	local desktop = { bodyText = 18, fieldText = 17, headingText = 20 }
	function L.new()
		local u = { desktop = desktop }
		local transitions = setmetatable({}, { __mode = "k" })
		function u.animate(object, channel, duration, goal, easing, allowReduced)
			local channels = transitions[object]
			if not channels then
				channels = {}
				transitions[object] = channels
			end
			if channels[channel] then
				channels[channel]:Cancel()
				channels[channel] = nil
			end
			if duration == 0 or (GuiService.ReducedMotionEnabled and not allowReduced) then
				for k, v in pairs(goal) do
					object[k] = v
				end
				return nil
			end
			local tween = TweenService:Create(
				object,
				TweenInfo.new(duration, easing or Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
				goal
			)
			channels[channel] = tween
			tween.Completed:Once(function()
				if channels[channel] == tween then
					channels[channel] = nil
				end
				tween:Destroy()
			end)
			tween:Play()
			return tween
		end
		function u.pointerHover()
			return UIS.MouseEnabled and UIS:GetLastInputType() ~= Enum.UserInputType.Touch
		end
		for k, v in pairs({
			base = "17191C",
			raised = "1D1F22",
			header = "25282C",
			line = "383C41",
			subline = "2D3034",
			strong = "50555B",
			field = "24272B",
			hover = "2F3338",
			pressed = "393E44",
			selected = "30353B",
			tray = "25282C",
			white = "F3F4F5",
			bone = "EEEEEA",
			copy = "CED2D6",
			quiet = "A5AAB2",
			ink = "1D2023",
			rail = "535960",
			off = "363B40",
		}) do
			u[k] = Color3.fromHex(v)
		end
		local base = Font.fromEnum(Enum.Font.BuilderSans)
		local mono = Font.fromEnum(Enum.Font.RobotoMono)
		local function font(family, weight)
			return Font.new(family.Family, Enum.FontWeight[weight], Enum.FontStyle.Normal)
		end
		local fonts = {
			body = font(base, "Regular"),
			medium = font(base, "Medium"),
			strong = font(base, "SemiBold"),
			display = font(base, "SemiBold"),
			heading = font(base, "Bold"),
			mono = font(mono, "Medium"),
		}
		u.fonts = fonts

		function u.new(class, parent, props)
			local obj = Instance.new(class)
			for k, v in pairs(props or {}) do
				obj[k] = v
			end
			obj.Parent = parent
			return obj
		end
		function u.put(obj, x, y, w, h)
			obj.Position = UDim2.fromOffset(math.round(x), math.round(y))
			obj.Size = UDim2.fromOffset(math.max(0, math.round(w)), math.max(0, math.round(h)))
			return obj
		end
		function u.frame(p, n, color)
			return u.new("Frame", p, {
				Name = n,
				BorderSizePixel = 0,
				BackgroundColor3 = color or u.base,
				BackgroundTransparency = color and 0 or 1,
			})
		end
		function u.text(p, n, value, size, tint, weight, align)
			return u.new("TextLabel", p, {
				Name = n,
				Text = value,
				TextSize = size,
				TextColor3 = tint or u.copy,
				FontFace = fonts[weight] or fonts.body,
				TextXAlignment = align or Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				BorderSizePixel = 0,
				BackgroundTransparency = 1,
			})
		end
		function u.corner(obj, amount)
			return u.new("UICorner", obj, { CornerRadius = UDim.new(0, amount) })
		end
		function u.border(obj, tint)
			return u.new(
				"UIStroke",
				obj,
				{ ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 1, Color = tint or u.line }
			)
		end
		function u.rule(p, x, y, w, h, tint)
			return u.put(u.frame(p, "Rule", tint or u.line), x, y, w, h or 1)
		end
		function u.draw(p, x1, y1, x2, y2, tint, weight)
			local dx, dy = x2 - x1, y2 - y1
			local node = u.frame(p, "Stroke", tint or u.quiet)
			node.AnchorPoint = Vector2.new(0.5, 0.5)
			node.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
			node.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), weight or 1.35)
			node.Rotation = math.deg(math.atan2(dy, dx))
		end
		function u.icon(p, n, x, y, tint)
			local icon = u.put(u.frame(p, n), x, y, 16, 16)
			tint = tint or u.quiet
			local function l(a, b, c, d, w)
				u.draw(icon, a, b, c, d, tint, w)
			end
			if n == "Down" then
				l(4, 6, 8, 10)
				l(8, 10, 12, 6)
			elseif n == "Close" then
				l(4, 4, 12, 12, 1.55)
				l(12, 4, 4, 12, 1.55)
			elseif n == "Check" then
				l(3, 8, 6.5, 11.5, 1.6)
				l(6.5, 11.5, 13, 4.5, 1.6)
			elseif n == "Search" then
				local ring = u.put(u.frame(icon, "Lens"), 2.5, 2.5, 8, 8)
				u.corner(ring, 8)
				u.border(ring, tint)
				l(9.5, 9.5, 14, 14)
			elseif n == "Browse" then
				l(2, 4, 14, 4)
				l(2, 8, 10, 8)
				l(2, 12, 14, 12)
			elseif n == "Resize" then
				l(3, 13, 13, 3)
				l(8, 13, 13, 8)
			elseif n == "Back" then
				l(11, 4, 6, 8)
				l(6, 8, 11, 12)
			elseif n == "Dependency" then
				l(4, 3, 4, 11)
				l(4, 11, 12, 11)
			end
			return icon
		end
		function u.focus(button)
			local ring = u.frame(button, "Focus")
			ring.Size = UDim2.fromScale(1, 1)
			ring.ZIndex = 5
			u.border(ring, u.bone)
			u.corner(ring, 5)
			ring.Visible = false
			button.SelectionImageObject = ring
			button.SelectionGained:Connect(function()
				ring.Visible = true
			end)
			button.SelectionLost:Connect(function()
				ring.Visible = false
			end)
		end
		function u.button(p, n, option, callback)
			option = option or {}
			local b = u.new("TextButton", p, {
				Name = n,
				Text = "",
				AutoButtonColor = false,
				BorderSizePixel = 0,
				BackgroundColor3 = option.bg or u.base,
				BackgroundTransparency = option.bg and 0 or 1,
				Selectable = option.selectable ~= false,
			})
			u.corner(b, option.radius or 5)
			local outline = option.stroke and u.border(b, option.stroke)
			if option.selectable ~= false then
				u.focus(b)
			end
			local hover, held = false, false
			local baseColor = option.bg
			local function paint(duration)
				local color = held and (option.pressed or u.pressed) or hover and (option.hover or u.hover) or baseColor
				local target = { BackgroundTransparency = color and 0 or 1 }
				if color then
					if b.BackgroundTransparency >= 0.999 then
						b.BackgroundColor3 = color
					end
					target.BackgroundColor3 = color
				end
				u.animate(b, "Surface", duration, target, Enum.EasingStyle.Quad, true)
				if outline then
					u.animate(
						outline,
						"Surface",
						duration,
						{ Color = (hover or held) and u.strong or option.stroke },
						Enum.EasingStyle.Quad,
						true
					)
				end
			end
			if option.paint ~= false then
				b.MouseEnter:Connect(function()
					if not u.pointerHover() then
						return
					end
					hover = true
					paint(0.10)
				end)
				b.MouseLeave:Connect(function()
					if not hover and not held then
						return
					end
					hover = false
					held = false
					paint(0.12)
				end)
				b.MouseButton1Down:Connect(function()
					held = true
					paint(0.10)
				end)
				b.MouseButton1Up:Connect(function()
					held = false
					paint(0.12)
				end)
			end
			if callback then
				b.Activated:Connect(callback)
			end
			return b,
				function(color)
					if baseColor == color then
						return
					end
					baseColor = color
					paint(0.10)
				end
		end
		function u.scroll(p, n)
			return u.new("ScrollingFrame", p, {
				Name = n,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				CanvasSize = UDim2.fromOffset(0, 0),
				ScrollBarThickness = 0,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
			})
		end
		function u.input(p, placeholder)
			return u.new("TextBox", p, {
				Name = "Input",
				Text = "",
				PlaceholderText = placeholder,
				PlaceholderColor3 = u.quiet,
				FontFace = fonts.body,
				TextColor3 = u.white,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextSize = 14,
				ClearTextOnFocus = false,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Selectable = true,
			})
		end
		return u
	end
	return L
end)()

local Controls = (function()
	local UIS = game:GetService("UserInputService")
	local GS = game:GetService("GuiService")
	local TextService = game:GetService("TextService")
	local Controls = {}
	local function optionWidth(trigger, label, decorated, viewport)
		return math.min(math.max(1, viewport - 16), math.max(trigger, 174, label + (decorated and 68 or 46)))
	end

	local function sliderMetrics(width, valueWidth)
		local valueX = width - valueWidth - 4
		return width - 8, valueX, valueX - 8
	end

	local function fieldControlBox(touch, rightEdge, y, rowHeight)
		local width, height = 116, 32
		if touch then
			width, height = 100, 44
		end
		return rightEdge - width, y + (rowHeight - height) / 2, width, height
	end

	function Controls.mount(u, host, touch)
		local desktop = u.desktop
		local C = { keys = {}, sliders = {}, desktopSliderHeight = 54 }
		local p = u.put
		local right = Enum.TextXAlignment.Right
		local center = Enum.TextXAlignment.Center
		local overlay, anchor, previousSelection
		local overlayListener
		local outgoing, offset, settled
		local function pointerAnimation()
			local last = UIS:GetLastInputType()
			return not GS.ReducedMotionEnabled
				and last ~= Enum.UserInputType.Keyboard
				and not last.Name:match("^Gamepad")
		end
		local veil = u.new("TextButton", host, {
			Name = "MenuDismiss",
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Selectable = false,
			Visible = false,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 19,
		})
		function C.bind(button, fn)
			C.keys[button] = fn
			button.Activated:Connect(fn)
			button.Destroying:Connect(function()
				C.keys[button] = nil
			end)
		end
		function C.close(restore)
			if not overlay then
				if not restore and outgoing then
					outgoing:Destroy()
					outgoing = nil
				end
				return false
			end
			local old = overlay
			overlay, anchor = nil, nil
			veil.Visible = false
			if overlayListener then
				overlayListener(false)
				overlayListener = nil
			end
			if outgoing then
				outgoing:Destroy()
				outgoing = nil
			end
			if restore and offset and settled and pointerAnimation() then
				outgoing = old
				old.Interactable = false
				old.ZIndex = 18
				local outline = old:FindFirstChildWhichIsA("UIStroke")
				if outline then
					outline.Enabled = false
				end
				u.animate(old, "Position", 0.15, { Position = settled + UDim2.fromOffset(0, offset) })
				u.animate(old, "Opacity", 0.15, { GroupTransparency = 1 })
				task.delay(0.15, function()
					if outgoing ~= old then
						return
					end
					outgoing = nil
					old:Destroy()
				end)
			else
				old:Destroy()
			end
			offset, settled = nil, nil
			if restore and previousSelection and previousSelection.Parent then
				GS.SelectedObject = previousSelection
			end
			previousSelection = nil
			return true
		end
		function C.layer()
			return overlay
		end
		veil.Activated:Connect(function()
			C.close(true)
		end)

		local function placeOverlay(rect, travel, duration)
			if outgoing then
				outgoing:Destroy()
				outgoing = nil
			end
			local panel = u.new(
				"CanvasGroup",
				host,
				{ Name = "Options", BackgroundColor3 = u.tray, BorderSizePixel = 0, ZIndex = 20, SelectionGroup = true }
			)
			u.corner(panel, 6)
			u.border(panel, u.strong).BorderStrokePosition = Enum.BorderStrokePosition.Inner
			p(panel, table.unpack(rect))
			previousSelection = GS.SelectedObject
			veil.Visible = true
			overlay = panel
			if travel then
				offset = travel
				settled = panel.Position
				if pointerAnimation() then
					panel.Position = settled + UDim2.fromOffset(0, travel)
					panel.GroupTransparency = 0.5
					u.animate(panel, "Position", duration or 0.16, { Position = settled })
					u.animate(panel, "Opacity", duration or 0.16, { GroupTransparency = 0 }, Enum.EasingStyle.Quad)
				end
			end
			return panel
		end
		local function launch(drop, items, getValue, change, multiple, setOpen, optionIcon)
			if anchor == drop then
				C.close(true)
				return
			end
			C.close(false)
			setOpen(true)
			overlayListener = setOpen
			anchor = drop
			local rowHeight = touch and 44 or 36
			local textSize = touch and 14 or desktop.bodyText
			local max = touch and 2.65 or 4
			local viewport = host.AbsoluteSize
			local listHeight = math.min(math.min(#items, max) * rowHeight, math.max(0, viewport.Y - 26))
			local height = math.ceil(listHeight + 10)
			local width = drop.AbsoluteSize.X
			local icons, hasIcons, longest = {}, false, 0
			if not touch then
				for i, item in ipairs(items) do
					local asset = optionIcon and optionIcon(item)
					if asset then
						icons[i] = asset
						hasIcons = true
					end
					local size = TextService:GetTextSize(
						tostring(item),
						textSize,
						Enum.Font.BuilderSansMedium,
						Vector2.new(10000, 1000)
					)
					longest = math.max(longest, size.X)
				end
				width = optionWidth(width, longest, hasIcons, viewport.X)
			end
			local pos = drop.AbsolutePosition - host.AbsolutePosition
			local y = pos.Y + drop.AbsoluteSize.Y + 5
			local travel = -4
			if y + height > viewport.Y - 8 then
				y = pos.Y - height - 5
				travel = 4
			end
			local x = touch and pos.X or pos.X + drop.AbsoluteSize.X - width
			local panel = placeOverlay({
				math.clamp(x, 8, math.max(8, viewport.X - width - 8)),
				math.clamp(y, 8, math.max(8, viewport.Y - height - 8)),
				width,
				height,
			}, travel)
			local scroller = u.scroll(panel, "List")
			p(scroller, 4, 4, width - 8, listHeight)
			scroller.CanvasSize = UDim2.fromOffset(0, #items * rowHeight)
			local refresh = {}
			for i, item in ipairs(items) do
				local row, skin = u.button(scroller, "Option" .. i, {})
				p(row, 0, (i - 1) * rowHeight, width - 8, rowHeight)
				local label = u.text(row, "Text", item, textSize, u.copy, "medium")
				local left = multiple and 32 or 9
				if icons[i] then
					p(
						u.new("ImageLabel", row, {
							Name = "FieldIcon",
							Image = icons[i],
							BackgroundTransparency = 1,
							ScaleType = Enum.ScaleType.Fit,
						}),
						left,
						(rowHeight - 18) / 2,
						18,
						18
					)
				end
				left += hasIcons and 22 or 0
				p(label, left, 0, width - left - (multiple and 12 or 33), rowHeight)
				local box, mark, border
				if multiple then
					box = p(u.frame(row, "Box", u.tray), 8, (rowHeight - 15) / 2, 15, 15)
					u.corner(box, 3)
					border = u.border(box, u.strong)
					mark = u.icon(box, "Check", 0, 0, u.ink)
				else
					mark = u.icon(row, "Check", width - 30, (rowHeight - 16) / 2, u.bone)
				end
				refresh[i] = function()
					local chosen = getValue(item)
					mark.Visible = chosen
					label.TextColor3 = chosen and u.white or u.copy
					skin(chosen and u.selected or nil)
					if box then
						box.BackgroundColor3 = chosen and u.bone or u.tray
						border.Color = chosen and u.bone or u.strong
					end
				end
				C.bind(row, function()
					change(item)
					if multiple then
						for _, update in ipairs(refresh) do
							update()
						end
					else
						C.close(true)
					end
				end)
				refresh[i]()
				if i == 1 and previousSelection then
					GS.SelectedObject = row
				end
			end
		end
		function C.toggle(parent, initial, changed)
			local hit = u.button(parent, "Control", { paint = false })
			local paint = u.text(hit, "State", "", 12, u.quiet, "medium", right)
			paint.Visible = touch
			local track = u.frame(hit, "Track", u.field)
			u.corner(track, 10)
			local border = u.border(track, u.strong)
			local thumb = u.frame(track, "Thumb", u.quiet)
			u.corner(thumb, 8)
			local hovered = false
			local function paintTrack(value, duration)
				local fill = value and u.bone or u.off
				local stroke = value and u.bone or u.strong
				if hovered then
					fill = fill:Lerp(u.white, 0.12)
					stroke = stroke:Lerp(u.white, 0.16)
				end
				u.animate(track, "State", duration, { BackgroundColor3 = fill }, Enum.EasingStyle.Quad, true)
				u.animate(border, "State", duration, { Color = stroke }, Enum.EasingStyle.Quad, true)
			end
			local function set(value, animate)
				hit:SetAttribute("Value", value)
				paint.Text = value and "On" or "Off"
				paint.TextColor3 = value and u.copy or u.quiet
				local duration = animate and 0.12 or 0
				paintTrack(value, duration)
				local pos = touch and UDim2.fromOffset(value and 21 or 3, 3) or UDim2.fromOffset(value and 18 or 3, 2)
				u.animate(
					thumb,
					"Ink",
					duration,
					{ BackgroundColor3 = value and u.ink or u.quiet },
					Enum.EasingStyle.Quad,
					true
				)
				u.animate(thumb, "Slide", duration, { Position = pos })
			end
			hit.MouseEnter:Connect(function()
				if not u.pointerHover() then
					return
				end
				hovered = true
				paintTrack(hit:GetAttribute("Value"), 0.10)
			end)
			hit.MouseLeave:Connect(function()
				if not hovered then
					return
				end
				hovered = false
				paintTrack(hit:GetAttribute("Value"), 0.12)
			end)
			C.bind(hit, function()
				local value = not hit:GetAttribute("Value")
				set(value, true)
				if changed then
					changed(value)
				end
			end)
			set(initial, false)
			return function(x, y, h)
				local hitWidth = touch and 74 or 42
				p(hit, x - hitWidth, y, hitWidth, h)
				p(paint, 0, 0, 33, h)
				local trackWidth = touch and 35 or 31
				local trackHeight = touch and 17 or 14
				p(track, hitWidth - trackWidth, (h - trackHeight) / 2, trackWidth, trackHeight)
				thumb.Size = UDim2.fromOffset(touch and 11 or 10, touch and 11 or 10)
				return hitWidth
			end,
				set
		end
		function C.slider(parent, initial, bounds, changed)
			local hit = u.button(parent, "Control", { paint = false })
			local track = u.frame(hit, "Track", u.rail)
			hit.MouseEnter:Connect(function()
				if u.pointerHover() then
					u.animate(
						track,
						"Hover",
						0.10,
						{ BackgroundColor3 = u.rail:Lerp(u.white, 0.18) },
						Enum.EasingStyle.Quad,
						true
					)
				end
			end)
			hit.MouseLeave:Connect(function()
				u.animate(track, "Hover", 0.12, { BackgroundColor3 = u.rail }, Enum.EasingStyle.Quad, true)
			end)
			u.corner(track, 4)
			local fill = u.frame(track, "Fill", u.bone)
			u.corner(fill, 4)
			local thumb = u.frame(track, "Thumb", u.bone)
			thumb.AnchorPoint = Vector2.new(0.5, 0.5)
			thumb.Size = UDim2.fromOffset(7, 12)
			u.corner(thumb, 2)
			local divider = touch and u.frame(hit, "Divider", u.line)
			local amount = u.text(touch and hit or parent, "Value", "", touch and 12 or 15, u.white, "mono", right)
			local lo, hi = bounds[1], bounds[2]
			local function formatValue(value)
				return (bounds.precise == false and string.format("%.2f", value) or tostring(value))
					.. (bounds.suffix or "")
			end
			local function set(v)
				local value = math.clamp(bounds.precise == false and v or math.round(v), lo, hi)
				hit:SetAttribute("Value", value)
				amount.Text = formatValue(value)
				local pct = hi == lo and 0 or (value - lo) / (hi - lo)
				fill.Size = UDim2.fromScale(pct, 1)
				thumb.Position = UDim2.fromScale(pct, 0.5)
			end
			local function slide(x)
				set(lo + (hi - lo) * (x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X))
				if changed then
					changed(hit:GetAttribute("Value"))
				end
			end
			local move, release, blur
			local function stopDrag()
				if move then
					move:Disconnect()
					release:Disconnect()
					blur:Disconnect()
					move, release, blur = nil, nil, nil
				end
			end
			hit.InputBegan:Connect(function(inp)
				local kind = inp.UserInputType
				local mouse = kind == Enum.UserInputType.MouseButton1
				if move or (not mouse and kind ~= Enum.UserInputType.Touch) then
					return
				end
				move = UIS.InputChanged:Connect(function(change)
					if change == inp or (mouse and change.UserInputType == Enum.UserInputType.MouseMovement) then
						slide(change.Position.X)
					end
				end)
				release = UIS.InputEnded:Connect(function(ended)
					if ended == inp then
						stopDrag()
					end
				end)
				blur = UIS.WindowFocusReleased:Connect(stopDrag)
				slide(inp.Position.X)
			end)
			hit.Destroying:Connect(function()
				stopDrag()
				C.sliders[hit] = nil
			end)
			C.sliders[hit] = function(delta)
				set(hit:GetAttribute("Value") + delta)
				if changed then
					changed(hit:GetAttribute("Value"))
				end
			end
			set(initial)
			local valueWidth = touch and (20 + #(bounds.suffix or "") * 5)
				or math.max(34, math.ceil(utf8.len(formatValue(lo)) * 9), math.ceil(utf8.len(formatValue(hi)) * 9))
			return function(x, y, h, areaWidth, inset)
				if not touch then
					local left = inset or 0
					local width = areaWidth - 2 * left
					local railWidth, valueX, labelWidth = sliderMetrics(width, valueWidth)
					p(amount, left + valueX, y, valueWidth, 28)
					p(hit, left, y + 28, width, h - 28)
					p(track, 4, (h - 28 - 3) / 2, railWidth, 3)
					return labelWidth, 28
				end
				p(track, 2, (h - 3) / 2, 104, 3)
				p(divider, 117, (h - 15) / 2, 1, 15)
				p(hit, x - 123 - valueWidth, y, 123 + valueWidth, h)
				p(amount, 123, 0, valueWidth, h)
				return 123 + valueWidth
			end,
				set
		end
		function C.select(parent, initial, items, multiple, changed, optionIcon)
			local values = {}
			local value = initial
			if multiple then
				for _, item in ipairs(initial) do
					values[item] = true
				end
			end
			local hit, skin = u.button(parent, "Control", { bg = u.field, stroke = u.line })
			local caption = u.text(hit, "Text", "", touch and 13 or desktop.fieldText, u.copy, "medium")
			local arrow = u.icon(hit, "Down", 0, 0, u.quiet)
			local meter, number
			if multiple then
				meter = u.frame(hit, "Count", u.bone)
				u.corner(meter, 3)
				number = u.text(meter, "Value", "", touch and 11 or 14, u.ink, "mono", center)
			end
			local width = multiple and 176 or (touch and 110 or 120)
			local compact = false
			local function update()
				if not multiple then
					caption.Text = value
					hit:SetAttribute("Value", value)
					return
				end
				local names = {}
				for _, item in ipairs(items) do
					if values[item] then
						table.insert(names, item)
					end
				end
				local n = #names
				if n == 0 then
					caption.Text = "None"
				elseif n == 1 then
					caption.Text = names[1]
				elseif compact and #names[1] <= 8 then
					caption.Text = names[1] .. " +" .. (n - 1)
				elseif compact then
					caption.Text = "Selected"
				elseif n == 2 and #(names[1] .. names[2]) <= 14 then
					caption.Text = table.concat(names, ", ")
				else
					caption.Text = tostring(n) .. " selected"
				end
				number.Text = string.format("%d / %d", n, #items)
				meter.BackgroundColor3 = n > 0 and u.bone or u.off
				number.TextColor3 = n > 0 and u.ink or u.copy
				hit:SetAttribute("SelectionCount", n)
			end
			update()
			local function selected(item)
				return multiple and values[item] == true or not multiple and value == item
			end
			local function choose(item)
				if multiple then
					values[item] = not values[item]
				else
					value = item
				end
				update()
				if changed then
					if multiple then
						local selection = {}
						for _, name in ipairs(items) do
							if values[name] then
								table.insert(selection, name)
							end
						end
						changed(selection)
					else
						changed(value)
					end
				end
			end
			C.bind(hit, function()
				launch(hit, items, selected, choose, multiple, function(open)
					skin(open and u.selected or u.field)
					u.animate(arrow, "Turn", 0.12, { Rotation = open and 180 or 0 })
					hit:SetAttribute("Expanded", open)
				end, optionIcon)
			end)
			return function(x, y, h, columnWidth)
				local useCompact = multiple and not touch and columnWidth < 326
				if useCompact ~= compact then
					compact = useCompact
					width = compact and 156 or 176
					update()
				end
				local height = touch and 44 or 32
				local meterWidth = touch and 37 or 56
				p(hit, x - width, y + (h - height) / 2, width, height)
				p(caption, 8, 0, width - (multiple and meterWidth + 38 or 32), height)
				p(arrow, width - 21, (height - 16) / 2, 16, 16)
				if meter then
					local meterHeight = touch and 17 or 20
					p(meter, width - meterWidth - 25, (height - meterHeight) / 2, meterWidth, meterHeight)
					p(number, 0, 0, meterWidth, meterHeight)
				end
				return width
			end, function(selection)
				if multiple then
					table.clear(values)
					for _, item in ipairs(selection) do
						values[item] = true
					end
				else
					value = selection
				end
				update()
			end
		end
		function C.action(parent, title, action)
			local btn = u.button(parent, "Control", { bg = u.field, stroke = u.line })
			local text = u.text(btn, "Text", title, touch and 13 or desktop.fieldText, u.copy, "medium", center)
			C.bind(btn, action)
			return function(x, y, h)
				local left, top, width, height = fieldControlBox(touch, x, y, h)
				p(btn, left, top, width, height)
				p(text, 6, 0, width - 12, height)
				return width
			end
		end
		function C.textbox(box)
			box.AnchorPoint = Vector2.zero
			box.BackgroundColor3 = u.field
			box.BorderSizePixel = 0
			box.FontFace = u.fonts.medium
			box.TextSize = desktop.fieldText
			box.TextScaled = false
			box.TextXAlignment = Enum.TextXAlignment.Center
			box:FindFirstChildWhichIsA("UICorner").CornerRadius = UDim.new(0, 5)
			u.border(box, u.line)
			return function(x, y, h)
				local left, top, width, height = fieldControlBox(false, x, y, h)
				p(box, left, top, width, height)
				return width
			end
		end
		function C.dialog()
			C.close(false)
			local width = math.min(340, host.AbsoluteSize.X - 32)
			local height = 172
			local panel = placeOverlay(
				{ (host.AbsoluteSize.X - width) / 2, (host.AbsoluteSize.Y - height) / 2, width, height },
				4,
				0.20
			)
			panel.Name = "AmuletPreview"
			p(u.text(panel, "Title", "King Beetle Amulet", 24, u.white, "display"), 16, 9, width - 32, 40)
			u.rule(panel, 16, 53, width - 32, 1, u.strong)
			p(u.text(panel, "Label", "Convert rate filter", 15, u.copy), 16, 64, width - 111, 39)
			local toggle = C.toggle(panel, true)
			toggle(width - 16, 64, 39)
			u.rule(panel, 16, 107, width - 32, 1)
			local action = C.action(panel, "Done", function()
				C.close(true)
			end)
			action(width - 16, 116, 43)
		end
		return C
	end
	return Controls
end)()

local Contents = (function()
	return {
		icons = {
			Information = "101200119141684",
			Farm = "98468883920281",
			Sprouts = "106276112840593",
			Puffshrooms = "103951583199082",
			Planters = "75635149228058",
			["Monsters & Bosses"] = "129640727843651",
			["Monsters Timers"] = "76238972196430",
			Quests = "100982721820924",
			["Robo Bear Challenge"] = "87465123962474",
			["Memory Match"] = "89838213736875",
			Materials = "120161860287483",
			Blender = "128818707335394",
			["Dapper Bear Shop"] = "128739091501140",
			["Wind Shrine"] = "76358308622004",
			Stickers = "90178883010761",
			["Hive Editor"] = "108614571815180",
			Toys = "128739091501140",
			Profiles = "109512863736133",
			Interface = "109512863736133",
		},
		navigation = {
			{ "Main", "Information" },
			{ "Farming", "Farm", "Sprouts", "Puffshrooms", "Planters" },
			{ "Combat", "Monsters & Bosses", "Monsters Timers" },
			{ "Activities", "Quests", "Robo Bear Challenge", "Memory Match" },
			{ "Items", "Materials", "Blender", "Dapper Bear Shop", "Wind Shrine", "Stickers" },
			{ "Hive", "Hive Editor" },
			{ "Toys", "Toys" },
			{ "Settings", "Profiles", "Interface" },
		},
		sections = {
			{
				"Monsters",
				1,
				{ "toggle", "Auto Avoid Mobs", true },
				{
					"multi",
					"Auto Kill Monsters",
					{ "Ladybug", "Spider" },
					{ "Ladybug", "Rhino Beetle", "Spider", "Mantis" },
				},
			},
			{
				"Bosses",
				2,
				{ "toggle", "Wait for Baby Love", false },
				{ "toggle", "Auto Kill Tunnel Bear", true },
				{ "toggle", "Auto Kill King Beetle", false },
				{ "toggle", "Auto King Beetle Amulet", false },
				{ "toggle", "Auto Keep Old", false },
				{ "button", "Configure Amulet", "Configure" },
			},
			{
				"Vicious Bee",
				1,
				{ "toggle", "Auto Kill Vicious Bee", false },
				{ "toggle", "Gifted Vicious Only", false },
				{ "slider", "Max Level", 7, { 1, 12 } },
			},
			{
				"Windy Bee",
				2,
				{ "toggle", "Auto Kill Windy Bee", false },
				{ "toggle", "Donate Cloud Vials", false },
				{ "slider", "Max Level", 25, { 1, 25 } },
			},
			{
				"Coconut Crab",
				1,
				{ "toggle", "Auto Kill Coconut Crab", false },
				{ "toggle", "Auto Oil", false },
				{ "select", "Kill Method", "Walk", { "Walk", "Tween" } },
			},
			{
				"Mondo Chick",
				2,
				{ "toggle", "Auto Kill Mondo Chick", false },
				{ "toggle", "Collect Mondo Loot", false },
				{ "toggle", "Prepare Before Spawn", false },
			},
			{
				"Commando Chick",
				1,
				{ "toggle", "Auto Kill Commando Chick", false },
				{ "toggle", "Respawn When Shell", false },
			},
			{
				"Ant Challenge",
				2,
				{ "toggle", "Auto Ant Challenge", false },
				{ "toggle", "Auto Buy Ant Pass", false },
				{ "toggle", "Auto Ant Amulet", false },
			},
			{ "Stump Snail", 1, { "toggle", "Train Stump Snail", false }, { "toggle", "Auto Shell Amulet", false } },
			{
				"Stick Bug Challenge",
				2,
				{ "toggle", "Auto Stick Bug", false },
				{ "toggle", "Destroy Totems", false },
				{ "toggle", "Collect Loot", false },
			},
		},
	}
end)()

local SearchCatalog = (function()
	local Catalog = {}

	local catalog = {
		["Information"] = {
			{ "Emergency", "Stop Everything" },
			{ "Home", "Uptime", "Server Uptime", "Session Honey", "Honey per Hour" },
			{ "Session Recovery", "Auto Rejoin" },
		},
		Farm = {
			{
				"Farming",
				"Auto Farm",
				"Select Field",
				"Auto Sprinkler",
				"Auto Dig",
				"Rotate Multiple Fields",
				"Second Field",
				"Third Field",
				"Field Interval (minutes)",
			},
			{
				"Farm Settings",
				"Farm Blooms",
				"Farm Petals",
				"Farm Bubbles",
				"Pop Star bubbles",
				"Smart Goal Planner",
				"Farm Precise Crosshairs",
				"Prioritize x10 marks",
				"Farm Under Clouds",
				"Farm Flames",
				"Auto Scorching Star",
				"Line Up X-Flame",
				"Scorching Target Stacks",
				"Auto Gummy Star",
				"Farm Fuzzy Bombs",
				"Farm Duped Tokens",
				"Allowed Duped Tokens",
				"Smiley wait",
				"Collect Coconuts",
				"Use Fast Tween",
				"Collect Showers",
				"Farm Under Balloons",
				"Ignore Honey Tokens",
				"Farm Fireflies",
				"Farm Leaves",
				"Farm Meteor Showers",
				"Farm Puppy Ball",
				"Farm Triangulate",
				"Farm Combo Coconuts",
				"Max combo",
				"Change Field (Alt)",
				"Farm Badges",
				"Auto Claim Badges",
				"Badge Priority",
				"Fast tween to rares",
				"Rares List",
				"Boost-Only Tokens / Flames",
				"Min field boost",
				"Wanted Field Boost",
				"Movement Radius",
				"Movement Chance",
				"Movement Type",
				"Farm Near Position",
				"Field Position",
			},
			{ "Token Priorities", "Priority List" },
			{
				"Convert Settings",
				"Convert Pollen",
				"Convert At",
				"Convert Hive Balloon",
				"Convert Balloon At",
				"Convert Balloon When Bag Full",
				"6x Bubble Bloat",
				"Enzymes for balloons",
				"Auto Honey Mask For Balloon",
				"Stand In Precise Crosshair At",
				"Instant Convert",
				"Wait Before Converting",
				"Time To Wait",
				"Convert Only When In Field",
				"Use Coconut To Convert",
				"Use Coconut At",
				"Use Snowflake To Convert",
				"Use Snowflake At",
				"Collect Festive Blessing",
				"Default Mask",
				"Maintain Cool Breeze",
				"Reset on hive return",
			},
		},
		Sprouts = {
			{
				"Sprout Settings",
				"Auto Plant Sprouts",
				"Plant During Day Only",
				"Plant During Night Only",
				"Amount To Plant",
				"Farm Sprouts",
				"Minimum Sprout Rarity",
				"Blocked Sprout Fields",
			},
			{ "Sprout Travel Tokens", "Token Whitelist", "Valuable Tokens" },
		},
		Puffshrooms = {
			{
				"Puffshrooms",
				"Farm Puffshrooms",
				"Maintain 100x Blessing",
				"Prefer High Level",
				"Min Level",
				"Max Level",
				"Min Remaining Seconds",
				"Minimum Rarity",
				"Blocked Fields",
				"Priority Fields",
			},
		},
		Planters = {
			{
				"Planters",
				"Auto Planters",
				"Method",
				"Cycle Manual Planter Fields",
				"Ignore Field Degradation",
				"Farm In Field",
				"Don't Harvest Smoking",
			},
			{ "Nectar", "Nectar Preset", "Allowed Planters", "Blocked Fields", "Priority", "Minimum" },
			{ "Harvest Settings", "Harvest At Percentage", "Harvest At", "Harvest After Time", "Time To Harvest" },
			{ "Planter Timers" },
			{ "Next Planters" },
			{ "Nectar Condenser", "Auto Nectar Condenser", "Nectars" },
			{
				"Monthly Rewards",
				"Enable Monthly Rewards",
				"Farm Super Smoothie",
				"Swirled Wax Planters",
				"Caustic Wax Planters",
			},
		},
		["Monsters Timers"] = { { "Monster Timers" } },
		Quests = {
			{ "Quests", "Auto Quest", "Auto Claim Quests" },
			{
				"Quest Settings",
				"Farm Pollen",
				"Best Blue Field",
				"Best Red Field",
				"Best White Field",
				"Farm Goo",
				"Goo Method",
				"Quest Plant Planters",
				"Allowed Planters",
				"Allow all NPC resource use",
				"Donate exact quest amount",
			},
			{ "Main Quest Toggles" },
			{ "Repeatable Quest Toggles" },
			{
				"Feed Settings",
				"Feed bees for quests",
				"Level bees for quests",
				"Feed target",
				"Reset Seasonal Quest Session",
			},
		},
		["Robo Bear Challenge"] = {
			{
				"Robo Bear Challenge",
				"Auto RBC",
				"Preset",
				"Use Cog Drives",
				"Stop at round limit",
				"Round limit",
				"Auto Next RBC Round",
				"Start RBC with passes",
				"Track RBC mobs",
			},
			{ "Quest Settings", "Reroll Quest Options", "Reroll Bee Options", "Reroll score threshold" },
			{
				"Upgrade Settings",
				"Reroll Upgrade Options",
				"Enable RBC upgrade policy",
				"Max level",
				"Rule rounds",
				"Priority",
				"Rule enabled",
				"Lock when faded",
				"Apply Rule",
			},
			{
				"Equipment Settings",
				"Min equipment round",
				"Purchase Cooldown (minutes)",
				"Maintain 10x Precision",
				"Auto RBC Mask (owned only)",
				"Auto RBC Tool (owned only)",
			},
			{ "Amulet Settings", "Auto Cog Amulet" },
		},
		["Memory Match"] = {
			{ "Memory Match", "Solve Memory Match", "Play memory match toys", "Memory Match time limit (sec)" },
		},
		Materials = { { "Materials", "Auto Use Items", "Items Types" } },
		Blender = {
			{
				"Blender Crafting",
				"Auto Blender Craft / Claim",
				"Recipe",
				"Count",
				"Allowed Quest Crafting Recipes",
				"Craft missing ingredients",
				"Use tickets to speed up",
			},
		},
		["Dapper Bear Shop"] = {
			{
				"Dapper Bear Shop",
				"Auto Beequip Shop",
				"Min potential",
				"Last shop slot",
				"Reset Beequip Shop Session",
			},
		},
		["Wind Shrine"] = { { "Wind Shrine", "Donate selected item", "Item to donate", "Donation amount" } },
		Stickers = {
			{
				"Stickers",
				"Stack stickers with tickets",
				"Auto Sticker Printer",
				"Printer Eggs",
				"Auto stack selected stickers",
				"Stacker Allowed Stickers",
				"Discard selected stickers",
				"Types to discard",
			},
		},
		["Hive Editor"] = {
			{
				"Progression",
				"Enable Auto Progression",
				"Run Progression Plan",
				"Let Plan Choose Farm Field",
				"Reset Progression Plan",
				"Auto Buy Hive Slots",
				"Target Bee Slots",
				"Auto Buy Basic Eggs",
				"Auto Hatch Basic Eggs",
			},
			{ "Auto Moon Amulet", "Auto Moon Amulet" },
			{ "Auto Star Amulet", "Auto Star Amulet", "Star Tier", "Double Passive Only" },
			{
				"Hive",
				"Auto Level Hive",
				"Target Hive Level",
				"Auto Royal Jelly",
				"Cell X (1-5)",
				"Cell Y (1-10)",
				"Target Bee",
				"Stop if Gifted",
				"Stop On Bee Rarity",
				"Auto Gifted Basic Bee",
				"Reset Roll Session",
				"Feed Neonberry",
				"Feed Type",
				"Bitterberry Amount",
				"Feed Bee Types",
				"Purchase Treats",
				"Feed Selected Bee",
			},
		},
		Toys = {
			{
				"Toys",
				"Toy Types",
				"Toys May Interrupt Gathering",
				"Conversions Between Toys",
				"Reset Local Toy Timers",
			},
			{ "Boosters", "Boosters Types" },
			{ "Dispensers", "Dispenser Types" },
		},
		Profiles = {
			{
				"Movement",
				"Enable Walk Speed",
				"Walk Speed",
				"Dynamic Walk Speed",
				"Walk Speed Multiplier",
				"Tween Speed",
			},
			{
				"Settings",
				"Config Name",
				"Upload Config",
				"Load Config",
				"Rename To",
				"Rename Config",
				"Delete Name",
				"Delete Config",
				"Autoload For Username",
			},
		},
		Interface = {
			{ "UI Settings", "Destroy Gui" },
			{
				"Anti Lag",
				"Remove Tokens (until rejoin)",
				"Remove Marks (until rejoin)",
				"Remove Flowers (until rejoin)",
				"Remove Balloons (until rejoin)",
				"Remove Decals (until rejoin)",
				"Remove Decorations",
				"Hide BSS UI",
			},
		},
	}
	Catalog.pages = catalog

	local function normalize(s)
		return (string.lower(s):gsub("[^%w%s]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$"))
	end

	function Catalog.build(contents)
		local index, seen = {}, {}
		local function add(category, page, section, title, kind)
			local token = table.concat({ page, section or "", title, kind }, "\0")
			if seen[token] then
				return
			end
			seen[token] = true
			table.insert(index, {
				category = category,
				page = page,
				section = section,
				title = title,
				kind = kind,
				haystack = normalize(table.concat({ category, page, section or "", title }, " ")),
				name = normalize(title),
			})
		end
		for _, group in ipairs(contents.navigation) do
			for i = 2, #group do
				local category, page = group[1], group[i]
				add(category, page, nil, page, "page")
				if page == "Monsters & Bosses" then
					for _, section in ipairs(contents.sections) do
						add(category, page, section[1], section[1], "section")
						for j = 3, #section do
							add(category, page, section[1], section[j][2], "setting")
						end
					end
				else
					for _, section in ipairs(catalog[page] or {}) do
						if section[1] ~= page then
							add(category, page, section[1], section[1], "section")
						end
						for j = 2, #section do
							add(category, page, section[1], section[j], "setting")
						end
					end
				end
			end
		end
		return index
	end

	function Catalog.find(index, raw)
		local query = normalize(raw)
		if query == "" then
			return {}
		end
		local words = {}
		for term in query:gmatch("%S+") do
			table.insert(words, term)
		end
		local ranked = {}
		for order, item in ipairs(index) do
			local all, inName = true, true
			for _, term in ipairs(words) do
				if not string.find(item.haystack, term, 1, true) then
					all = false
					break
				end
				if not string.find(item.name, term, 1, true) then
					inName = false
				end
			end
			if all and (not item.available or item.available()) then
				local rank = item.name == query and 0
					or string.sub(item.name, 1, #query) == query and 1
					or string.find(item.name, query, 1, true) and 2
					or inName and 3
					or 4
				table.insert(ranked, { item = item, rank = rank, order = order })
			end
		end
		table.sort(ranked, function(a, b)
			if a.rank == b.rank then
				return a.order < b.order
			end
			return a.rank < b.rank
		end)
		local results = {}
		for i, result in ipairs(ranked) do
			results[i] = result.item
		end
		return results
	end

	return Catalog
end)()

local SearchView = (function()
	local SearchView = {}
	function SearchView.mount(u, C, parent, index, catalog, touch, choose)
		local view = {}
		local p = u.put
		local screen = u.frame(parent, "SearchResults")
		local caption = u.text(screen, "Summary", "", touch and 14 or u.desktop.bodyText, u.quiet, "medium")
		local list = u.scroll(screen, "Matches")
		local detail = u.frame(parent, "PagePreview")
		local note = u.text(detail, "Summary", "Read-only preview", 13, u.quiet)
		local groups = u.scroll(detail, "Groups")
		local results, resultNodes, groupNodes = {}, {}, {}
		local width, height = 0, 0

		local function reflowResults()
			p(caption, 0, 0, width, 27)
			p(list, 0, 27, width, height - 27)
			local row = touch and 45 or 53
			for i, node in ipairs(resultNodes) do
				p(node.button, 0, (i - 1) * row, width, row - 1)
				p(node.label, 12, 4, width - 47, touch and 19 or 22)
				p(node.path, 12, touch and 22 or 26, width - 47, touch and 17 or 20)
				p(node.arrow, width - 30, (row - 16) / 2, 16, 16)
			end
			list.CanvasSize = UDim2.fromOffset(0, #resultNodes * row)
		end

		function view.search(raw)
			results = catalog.find(index, raw)
			list:ClearAllChildren()
			table.clear(resultNodes)
			list.CanvasPosition = Vector2.zero
			caption.Text = #results == 0 and "No matching pages or settings"
				or #results == 1 and "1 result across the menu"
				or tostring(#results) .. " results across the menu"
			for i, item in ipairs(results) do
				local b = u.button(list, "Result" .. i, { bg = u.raised })
				b:SetAttribute("Page", item.page)
				b:SetAttribute("Title", item.title)
				local label = u.text(b, "Title", item.title, touch and 15 or u.desktop.bodyText, u.white, "medium")
				local trail = item.category .. "  /  " .. item.page
				if item.kind == "setting" then
					trail ..= "  /  " .. item.section
				end
				local path = u.text(b, "Path", trail, touch and 12 or 15, u.quiet)
				local arrow = u.icon(b, "Back", 0, 0, u.quiet)
				arrow.Rotation = 180
				C.bind(b, function()
					choose(item)
				end)
				table.insert(resultNodes, { button = b, label = label, path = path, arrow = arrow })
			end
			reflowResults()
		end

		function view.first()
			return results[1]
		end

		local function reflowDetails()
			p(note, 0, 0, width, 26)
			p(groups, 0, 26, width, height - 26)
			local y, mark = 3, nil
			for _, node in ipairs(groupNodes) do
				p(node.panel, 0, y, width, 31 + #node.rows * 24)
				p(node.head, 0, 0, width, 30)
				p(node.heading, 11, 0, width - 24, 30)
				if node.panel:GetAttribute("Highlighted") then
					mark = y
				end
				for i, row in ipairs(node.rows) do
					local ry = 30 + (i - 1) * 24
					p(row.frame, 5, ry, width - 10, 24)
					p(row.label, 8, 0, width - 28, 24)
					if row.frame:GetAttribute("Highlighted") then
						mark = y + ry
					end
				end
				y += 40 + #node.rows * 24
			end
			groups.CanvasSize = UDim2.fromOffset(0, math.max(0, y))
			return mark
		end

		function view.open(page, item)
			groups:ClearAllChildren()
			table.clear(groupNodes)
			for j, section in ipairs(catalog.pages[page] or {}) do
				local panel = u.frame(groups, "Section" .. j, u.raised)
				u.corner(panel, 6)
				panel:SetAttribute("Title", section[1])
				local selected = item and item.kind == "section" and item.section == section[1]
				panel:SetAttribute("Highlighted", selected == true)
				local head = u.frame(panel, "Header", selected and u.selected or u.header)
				u.corner(head, 6)
				local heading = u.text(head, "Title", section[1], 16, u.white, "display")
				local node = { panel = panel, head = head, heading = heading, rows = {} }
				for i = 2, #section do
					local highlighted = item
						and item.kind == "setting"
						and section[1] == item.section
						and section[i] == item.title
					local row = u.frame(panel, "Setting" .. (i - 1), highlighted and u.selected or nil)
					u.corner(row, 4)
					row:SetAttribute("Title", section[i])
					row:SetAttribute("Highlighted", highlighted == true)
					local label = u.text(
						row,
						"Title",
						section[i],
						13,
						highlighted and u.white or u.copy,
						highlighted and "strong" or "body"
					)
					table.insert(node.rows, { frame = row, label = label })
				end
				table.insert(groupNodes, node)
			end
			local mark = reflowDetails()
			groups.CanvasPosition = Vector2.new(0, math.max(0, (mark or 0) - 22))
		end

		function view.resize(x, y, w, h)
			width, height = w, h
			p(screen, x, y, w, h)
			p(detail, x, y, w, h)
			reflowResults()
			reflowDetails()
		end

		function view.show(searching, showingPreview)
			screen.Visible = searching
			detail.Visible = showingPreview
		end

		return view
	end
	return SearchView
end)()

local Wordmark = (function()
	local Wordmark = {}
	local letterSpacing = 6
	local function path(x, y, ...)
		local output = { Vector2.new(x, y) }
		local a = output[1]
		for _, cmd in ipairs({ ... }) do
			if #cmd == 2 then
				a = Vector2.new(cmd[1], cmd[2])
				table.insert(output, a)
			else
				local b = Vector2.new(cmd[1], cmd[2])
				local c = Vector2.new(cmd[3], cmd[4])
				local d = Vector2.new(cmd[5], cmd[6])
				for i = 1, 10 do
					local t = i / 10
					local q = 1 - t
					table.insert(output, a * (q * q * q) + b * (3 * q * q * t) + c * (3 * q * t * t) + d * (t * t * t))
				end
				a = d
			end
		end
		return output
	end

	local shapes = {
		{
			path(
				0,
				15,
				{ 11, 15 },
				{ 11, 47 },
				{ 28, 31 },
				{ 42, 31 },
				{ 23, 50 },
				{ 43, 73 },
				{ 28, 73 },
				{ 15, 58 },
				{ 11, 62 },
				{ 11, 73 },
				{ 0, 73 }
			),
		},
		{
			path(
				36,
				51,
				{ 36, 39, 40, 34, 49, 28 },
				{ 94, 0 },
				{ 83, 17 },
				{ 112, 0 },
				{ 94, 22 },
				{ 109, 19 },
				{ 88, 34 },
				{ 89, 40, 88, 45, 88, 51 },
				{ 88, 64, 77, 74, 62, 74 },
				{ 47, 74, 36, 64, 36, 51 }
			),
			path(
				48,
				51,
				{ 48, 44, 54, 39, 62, 39 },
				{ 70, 39, 76, 44, 76, 51 },
				{ 76, 58, 70, 63, 62, 63 },
				{ 54, 63, 48, 58, 48, 51 }
			),
		},
		{
			path(
				88,
				32,
				{ 99, 32 },
				{ 99, 36 },
				{ 103, 32, 107, 30, 112, 30 },
				{ 119, 30, 124, 33, 127, 38 },
				{ 131, 32, 136, 30, 142, 30 },
				{ 152, 30, 161, 37, 161, 49 },
				{ 161, 73 },
				{ 149, 73 },
				{ 149, 50 },
				{ 149, 44, 146, 41, 140, 41 },
				{ 135, 41, 131, 45, 131, 51 },
				{ 131, 73 },
				{ 119, 73 },
				{ 119, 50 },
				{ 119, 44, 115, 41, 110, 41 },
				{ 104, 41, 100, 45, 100, 51 },
				{ 100, 73 },
				{ 88, 73 }
			),
		},
		{
			path(
				166,
				52,
				{ 166, 39, 176, 30, 189, 30 },
				{ 200, 30, 207, 36, 212, 44 },
				{ 184, 62 },
				{ 187, 64, 190, 64, 193, 64 },
				{ 199, 64, 202, 62, 205, 59 },
				{ 212, 67 },
				{ 207, 72, 200, 74, 192, 74 },
				{ 177, 74, 166, 66, 166, 52 }
			),
			path(
				178,
				52,
				{ 178, 45, 182, 40, 189, 40 },
				{ 193, 40, 196, 41, 198, 44 },
				{ 180, 55 },
				{ 178, 55, 178, 54, 178, 52 }
			),
		},
		{
			path(
				221,
				15,
				{ 233, 15 },
				{ 233, 31 },
				{ 248, 31 },
				{ 248, 41 },
				{ 233, 41 },
				{ 233, 55 },
				{ 233, 60, 236, 63, 241, 63 },
				{ 244, 63, 246, 62, 248, 61 },
				{ 248, 72 },
				{ 245, 73, 242, 74, 238, 74 },
				{ 227, 74, 221, 69, 221, 57 },
				{ 221, 41 },
				{ 215, 41 },
				{ 215, 31 },
				{ 221, 31 }
			),
		},
		{
			path(
				249,
				52,
				{ 249, 39, 258, 30, 270, 30 },
				{ 276, 30, 281, 32, 285, 36 },
				{ 285, 31 },
				{ 296, 31 },
				{ 296, 73 },
				{ 285, 73 },
				{ 285, 68 },
				{ 281, 72, 276, 74, 270, 74 },
				{ 258, 74, 249, 65, 249, 52 }
			),
			path(
				260,
				52,
				{ 260, 45, 265, 40, 272, 40 },
				{ 279, 40, 285, 45, 285, 52 },
				{ 285, 59, 279, 64, 272, 64 },
				{ 265, 64, 260, 59, 260, 52 }
			),
		},
	}

	local function spans(y)
		local result = {}
		for i, shape in ipairs(shapes) do
			local tracking = (i - 1) * letterSpacing
			local crossings = {}
			for _, contour in ipairs(shape) do
				local a = contour[#contour]
				for _, b in ipairs(contour) do
					if (a.Y > y) ~= (b.Y > y) then
						table.insert(crossings, a.X + (y - a.Y) * (b.X - a.X) / (b.Y - a.Y))
					end
					a = b
				end
			end
			table.sort(crossings)
			for i = 1, #crossings - 1, 2 do
				table.insert(result, { crossings[i] + tracking, crossings[i + 1] + tracking })
			end
		end
		return result
	end

	function Wordmark.mount(u, parent, width, tint)
		local totalWidth = 296 + (#shapes - 1) * letterSpacing
		local height = math.ceil(width * 74 / totalWidth)
		local logo = u.put(u.frame(parent, "Wordmark"), 0, 0, width, height)
		local resolution = 4
		local scale = width / totalWidth
		local opaque = resolution * resolution
		local grid = {}
		for y = 1, height do
			local covered = table.create(width, 0)
			for sy = 0, resolution - 1 do
				for _, range in ipairs(spans((y - 1 + (sy + 0.5) / resolution) / scale)) do
					local lo = math.max(0, math.ceil(range[1] * scale * resolution - 0.5))
					local hi = math.min(width * resolution - 1, math.ceil(range[2] * scale * resolution - 0.5) - 1)
					for sample = lo, hi do
						local cell = math.floor(sample / resolution) + 1
						covered[cell] += 1
					end
				end
			end
			for x = 1, width do
				covered[x] = math.min(covered[x], opaque)
			end
			grid[y] = covered
		end
		for y = 1, height do
			for x = 1, width do
				local alpha = grid[y][x]
				if alpha > 0 then
					local run = width - x + 1
					local w, h, area = 1, 1, 1
					for row = y, height do
						local across = 0
						while across < run and grid[row][x + across] == alpha do
							across += 1
						end
						if across == 0 then
							break
						end
						run = across
						local depth = row - y + 1
						if run * depth > area then
							w, h, area = run, depth, run * depth
						end
					end
					local ink = u.put(u.frame(logo, "Ink", tint), x - 1, y - 1, w, h)
					ink.BackgroundTransparency = 1 - alpha / opaque
					for ry = y, y + h - 1 do
						for rx = x, x + w - 1 do
							grid[ry][rx] = 0
						end
					end
				end
			end
		end
		return logo
	end

	return Wordmark
end)()

local GuiService = game:GetService("GuiService")
local UIS = game:GetService("UserInputService")
local Menu = {}
Menu.library = Library.new

function Menu.sectionGrid(width, touch, visibleCount)
	local gap = touch and 14 or 12
	local columns = touch and (width >= 604 and 2 or 1) or math.max(1, math.floor((width + gap) / (300 + gap)))
	if visibleCount then
		columns = math.min(columns, math.max(1, visibleCount))
	end
	return columns, math.max(1, (width - (columns - 1) * gap) / columns), gap
end

function Menu.packSections(heights, columns, gap)
	local assignments, totals = {}, {}
	for index, height in ipairs(heights) do
		if height then
			local column = 1
			if #totals < columns then
				column = #totals + 1
			else
				for i = 2, #totals do
					if totals[i] < totals[column] then
						column = i
					end
				end
			end
			assignments[index] = column
			totals[column] = (totals[column] or 0) + height + gap
		end
	end
	return assignments, #totals
end

function Menu.clampOrigin(offset, extent, viewport, leading, trailing)
	return math.max(leading, math.min(offset, viewport - extent - (trailing or leading)))
end

function Menu.validBounds(bounds)
	if type(bounds) ~= "table" then
		return false
	end
	for _, key in ipairs({ "x", "y", "width", "height" }) do
		local value = bounds[key]
		if type(value) ~= "number" or not (math.abs(value) < math.huge) then
			return false
		end
	end
	return bounds.width > 0 and bounds.height > 0
end

function Menu.loading(parent)
	local u = Library.new()
	local gui = u.new("ScreenGui", nil, {
		Name = "NeowiseV2Loading",
		DisplayOrder = 100,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	})
	local center = UDim2.fromScale(0.5, 0.5)
	local panel = u.new("CanvasGroup", gui, {
		Name = "Status",
		BackgroundColor3 = u.raised,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = GuiService.ReducedMotionEnabled and center or center + UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, -36, 0, 124),
		Interactable = false,
	})
	u.new("UISizeConstraint", panel, { MaxSize = Vector2.new(340, 124) })
	u.corner(panel, 11)
	u.border(panel, u.strong).BorderStrokePosition = Enum.BorderStrokePosition.Inner
	local wordmark = Wordmark.mount(u, panel, 116, u.white)
	wordmark.Position = UDim2.fromOffset(20, 20)
	local rule = u.frame(panel, "Rule", u.subline)
	rule.Position = UDim2.fromOffset(20, 66)
	rule.Size = UDim2.new(1, -40, 0, 1)
	local status = u.text(panel, "Status", "Loading menu…", 16, u.copy, "medium")
	status.Position = UDim2.fromOffset(20, 74)
	status.Size = UDim2.new(1, -40, 0, 32)
	local existing = parent:FindFirstChild(gui.Name)
	if existing then
		existing:Destroy()
	end
	gui.Parent = parent
	u.animate(panel, "Reveal", 0.18, { GroupTransparency = 0, Position = center })
	return gui,
		function()
			local duration = GuiService.ReducedMotionEnabled and 0 or 0.18
			local position = duration == 0 and center or center - UDim2.fromOffset(0, 6)
			u.animate(panel, "Reveal", duration, { GroupTransparency = 1, Position = position })
			return duration
		end
end

function Menu.searchItem(page, section, title, result, available)
	local function normalize(value)
		return value:lower():gsub("[^%w%s]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
	end
	return {
		category = "Menu",
		page = page,
		section = section,
		title = title,
		kind = result and (section == title and "section" or "setting") or "page",
		haystack = normalize(table.concat({ page, section or "", title }, " ")),
		name = normalize(title),
		result = result,
		available = available,
	}
end

function Menu.mount(pg, quit, live)
	local touch = if live then live.touch else UIS.TouchEnabled
	local function caption(text)
		return live and live.formatCaption and live.formatCaption(text) or text
	end
	local u = Library.new()
	local p = u.put
	local right = Enum.TextXAlignment.Right
	local center = Enum.TextXAlignment.Center
	local gui = u.new("ScreenGui", nil, {
		Name = "KometaMenuPrototype",
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		DisplayOrder = 80,
		ResetOnSpawn = false,
		ClipToDeviceSafeArea = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local host = u.frame(gui, "Viewport")
	host.Size = UDim2.fromScale(1, 1)
	if live and not touch then
		local launcher = u.button(gui, "KometaToggle", { bg = u.header, stroke = u.strong, radius = 10 })
		launcher.AnchorPoint = Vector2.new(0, 1)
		launcher.Position = UDim2.new(0, 10, 1, -12)
		launcher.Size = UDim2.fromOffset(42, 42)
		launcher.ZIndex = 30
		p(
			u.new("ImageLabel", launcher, {
				Name = "Icon",
				BackgroundTransparency = 1,
				Image = live.launcherIcon,
				ScaleType = Enum.ScaleType.Fit,
			}),
			7,
			7,
			28,
			28
		)
		launcher.Activated:Connect(live.toggle)
	end
	local C = Controls.mount(u, host, touch)
	local window = u.frame(host, "Window", u.base)
	local firstReveal = live ~= nil
	local entryTarget
	local function settleEntrance()
		if entryTarget then
			u.animate(window, "Entrance", 0, { Position = entryTarget })
			entryTarget = nil
		end
	end
	window.Active = true
	u.corner(window, 11)
	u.border(window, u.strong)
	local chrome = u.frame(window, "Header")
	chrome.Active = not touch
	local side = u.frame(window, "Sidebar")
	local brand = u.frame(chrome, "Brand")
	local wordmark = Wordmark.mount(u, brand, 106, u.white)
	local brandSize = wordmark.Size
	local desktopNavInset, navHeadingInset = 10, 8
	local hairline = u.frame(window, "SidebarRule", u.subline)
	local title = u.text(chrome, "PageTitle", "Monsters & Bosses", 27, u.white, "heading")
	local headerRule = u.frame(chrome, "HeaderRule", u.subline)
	local search = u.frame(chrome, "Search", u.field)
	u.corner(search, 5)
	local searchEdge = u.border(search, u.line)
	local searchIcon = u.icon(search, "Search", 8, 7, u.quiet)
	local input = u.input(search, caption("Search Menu"))
	input.TextSize = touch and 14 or u.desktop.bodyText
	input.Focused:Connect(function()
		searchEdge.Color = u.bone
	end)
	input.FocusLost:Connect(function()
		searchEdge.Color = u.line
	end)
	local clear = u.button(search, "Clear", { selectable = false })
	u.icon(clear, "Close", 4, 4, u.quiet)
	C.bind(clear, function()
		input.Text = ""
	end)
	local shortcut = u.text(search, "Shortcut", "Ctrl F", 12, u.quiet, "mono", center)
	u.corner(shortcut, 3)
	u.border(shortcut, u.subline)
	local close = u.button(chrome, "Close", {})
	local closeIcon = u.icon(close, "Close", 0, 0, u.quiet)
	C.bind(close, quit or function()
		gui:Destroy()
	end)
	local browse = u.button(chrome, "Browse", {})
	local browseIcon = u.icon(browse, "Browse", 0, 0, u.bone)
	local resize = u.button(window, "Resize", { selectable = false, paint = false })
	u.icon(resize, "Resize", 5, 5, u.quiet)
	local pages = u.scroll(window, "Page")
	local tail = u.frame(window, "ScrollEdge", u.base)
	tail.ZIndex = 2
	local scrim = u.new("UIGradient", tail, {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.55, 0.34),
			NumberSequenceKeypoint.new(1, 0),
		}),
	})
	local canvas = u.frame(pages, "Canvas")
	local navigation = u.scroll(side, "Navigation")
	local activePage = live and live.startPage or "Monsters & Bosses"
	local destination
	local openDestination
	local layout
	local searchView = SearchView.mount(
		u,
		C,
		window,
		live and live.index or SearchCatalog.build(Contents),
		SearchCatalog,
		touch,
		function(item)
			openDestination(item.page, item)
		end
	)
	local navGroups = {}
	local function key(s)
		return (s:gsub("[^%w]", ""))
	end
	for _, group in ipairs(live and live.navigation or Contents.navigation) do
		local heading = (not live or not touch) and u.button(navigation, key(group[1]) .. "Group", {})
		local headingText = heading and u.text(heading, "Title", caption(group[1]), touch and 12 or 17, u.copy, "strong")
		local arrow = heading and u.icon(heading, "Down", 0, 0, u.quiet)
		local record = { heading = heading, label = headingText, arrow = arrow, open = true, items = {} }
		table.insert(navGroups, record)
		for j = 2, #group do
			local name = group[j]
			local active = name == activePage
			local button, skin = u.button(navigation, key(name), { bg = active and u.selected or nil })
			local text = u.text(
				button,
				"Title",
				caption(name),
				touch and 14 or 19,
				active and u.white or u.copy,
				active and "strong" or (touch and "body" or "medium")
			)
			local icon = u.new("ImageLabel", button, {
				Name = "Icon",
				Image = live and (live.icons[name] or "") or "rbxassetid://" .. Contents.icons[name],
				ImageColor3 = active and u.bone or u.quiet,
				ScaleType = Enum.ScaleType.Fit,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
			})
			local track = u.frame(button, "Active", u.bone)
			u.corner(track, 1)
			track.Visible = active
			button:SetAttribute("Current", active)
			table.insert(
				record.items,
				{ control = button, label = text, icon = icon, mark = track, skin = skin, name = name }
			)
		end
	end
	local sections = {}
	local hHead = 44
	local hRow = touch and 48 or 44
	local sectionInset = touch and 14 or 11
	local groupGap = touch and 12 or 9
	local rowGap = touch and 4 or 2
	for _, data in ipairs(live and {} or Contents.sections) do
		local root = u.frame(canvas, key(data[1]), u.raised)
		u.corner(root, 7)
		local header = u.button(root, "Section", {
			bg = u.header,
			radius = 7,
			hover = u.header:Lerp(u.white, 0.045),
			pressed = u.header:Lerp(u.white, 0.075),
		})
		local mask = u.frame(header, "LowerEdge", u.header)
		header:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
			mask.BackgroundColor3 = header.BackgroundColor3
		end)
		local label = u.text(header, "Title", data[1], touch and 19 or u.desktop.headingText, u.white, "display")
		local arrow = u.icon(header, "Down", 0, 0, u.quiet)
		local group = {
			root = root,
			head = header,
			mask = mask,
			label = label,
			arrow = arrow,
			expanded = true,
			rows = {},
			title = data[1],
			col = data[2],
		}
		table.insert(sections, group)
		for i = 3, #data do
			local kind, name, init, opt = table.unpack(data[i])
			local row = u.frame(root, key(name))
			u.corner(row, 4)
			local labelText = u.text(row, "Label", name, touch and 16 or u.desktop.bodyText, u.copy)
			local control
			if kind == "toggle" then
				control = C.toggle(row, init)
			elseif kind == "slider" then
				control = C.slider(row, init, opt)
			elseif kind == "select" or kind == "multi" then
				control = C.select(row, init, opt, kind == "multi")
			else
				control = C.action(row, init, C.dialog)
			end
			local height = not touch and kind == "slider" and C.desktopSliderHeight or hRow
			table.insert(group.rows, { root = row, label = labelText, control = control, name = name, height = height })
		end
	end

	local width, height = 0, 0
	local preferWidth, preferHeight, origin
	local navWidth = 0
	local headerHeight = 0
	local browseOpen = false
	local compact = false
	local railX, bodyW = 0, 0
	local gesture
	local margin = touch and 8 or 18
	local leftMargin = live and not touch and 62 or margin
	local function positionWindow(x, y, area)
		return Vector2.new(
			Menu.clampOrigin(x, width, area.X, leftMargin, margin),
			Menu.clampOrigin(y, height, area.Y, margin)
		)
	end
	local function pageLayout(animated)
		if live then
			return
		end
		local columns, sectionWidth, gap = Menu.sectionGrid(bodyW, touch, #sections)
		local stride = sectionWidth + gap
		local y, heights = {}, {}
		for i = 1, columns do
			y[i] = 4
		end
		for i, s in ipairs(sections) do
			local height = hHead
			if s.expanded then
				for _, row in ipairs(s.rows) do
					height += row.height
				end
			end
			heights[i] = height + (height > hHead and rowGap or 0)
		end
		local packed = Menu.packSections(heights, columns, groupGap)
		for i, s in ipairs(sections) do
			local col = touch and columns == 2 and s.col or packed[i]
			local x = math.round((col - 1) * stride)
			local w = math.round(col * stride) - gap - x
			local thisY = hHead
			local expanded = s.expanded
			for _, r in ipairs(s.rows) do
				local highlighted = destination
					and destination.kind == "setting"
					and destination.section == s.title
					and destination.title == r.name
				r.root.BackgroundTransparency = highlighted and 0 or 1
				r.root.BackgroundColor3 = u.selected
				r.root:SetAttribute("Highlighted", highlighted == true)
				r.root.Visible = expanded
				if expanded then
					p(r.root, 0, thisY, w, r.height)
					local used, labelHeight = r.control(w - sectionInset, 0, r.height, w, sectionInset)
					p(
						r.label,
						sectionInset,
						0,
						labelHeight and used or w - used - 2 * sectionInset - 8,
						labelHeight or r.height
					)
					thisY += r.height
				end
			end
			if thisY > hHead then
				thisY += rowGap
			end
			s.label.TextColor3 = destination
					and destination.kind == "section"
					and destination.section == s.title
					and u.bone
				or u.white
			p(s.root, x, y[col], w, thisY)
			p(s.head, 1, 1, w - 2, hHead - 1)
			s.mask.Visible = expanded
			p(s.mask, 0, hHead - 9, w - 2, 7)
			p(s.label, sectionInset - 1, 0, w - 2 * sectionInset - 20, hHead - 1)
			p(s.arrow, w - sectionInset - 17, (hHead - 16) / 2, 16, 16)
			u.animate(s.arrow, "Turn", s == animated and 0.12 or 0, { Rotation = expanded and 180 or 0 })
			y[col] += thisY + groupGap
		end
		local content = math.max(table.unpack(y))
		p(canvas, 0, 0, bodyW, content)
		pages.CanvasSize = UDim2.fromOffset(0, content)
	end
	local function sidebarLayout(animated)
		local y = 2
		local navItem = touch and 44 or 38
		local groupRow = touch and 44 or 34
		local w = navigation.Size.X.Offset
		for _, g in ipairs(navGroups) do
			if g.heading then
				p(g.heading, 0, y, w, groupRow)
				p(g.label, navHeadingInset, 0, w - 35, groupRow)
				p(g.arrow, w - 24, (groupRow - 16) / 2, 16, 16)
				u.animate(g.arrow, "Turn", g == animated and 0.12 or 0, { Rotation = g.open and 0 or -90 })
				y += groupRow
			end
			for _, nav in ipairs(g.items) do
				nav.control.Visible = g.open
				if g.open then
					p(nav.control, 0, y, w, navItem)
					local iconSize = touch and 15 or 18
					p(nav.icon, 8, (navItem - iconSize) / 2, iconSize, iconSize)
					local labelX = touch and 28 or 36
					p(nav.label, labelX, 0, w - labelX - 4, navItem)
					if nav.mark then
						p(nav.mark, 0, 5, 2, navItem - 10)
					end
					y += navItem + 2
				end
			end
			y += 6
		end
		navigation.CanvasSize = UDim2.fromOffset(0, y + 2)
	end
	local function searching()
		return input.Text:match("%S") ~= nil
	end
	local function updateVisibility()
		local onSearch = searching()
		local showNav = not compact or browseOpen
		local bodyVisible = not compact or not browseOpen
		side.Visible = showNav
		pages.Visible = not live and bodyVisible and not onSearch and activePage == "Monsters & Bosses"
		searchView.show(
			bodyVisible and onSearch,
			not live and bodyVisible and not onSearch and activePage ~= "Monsters & Bosses"
		)
		if live then
			live.showContent(bodyVisible and not onSearch)
		end
		tail.Visible = pages.Visible
			and not touch
			and pages.CanvasSize.Y.Offset - pages.CanvasPosition.Y > pages.Size.Y.Offset + 3
		shortcut.Visible = not onSearch and not touch and width >= 600
		clear.Visible = input.Text ~= ""
		local inputWidth = search.Size.X.Offset
		local cut = shortcut.Visible and 86 or clear.Visible and 56 or 37
		p(input, 29, 0, inputWidth - cut, search.Size.Y.Offset)
	end
	layout = function()
		local area = host.AbsoluteSize
		if area.X < 120 or area.Y < 120 then
			return
		end
		settleEntrance()
		C.close(false)
		local maxW, maxH = area.X - leftMargin - margin, area.Y - margin * 2
		local minW, minH = math.min(465, maxW), math.min(320, maxH)
		width = math.clamp(preferWidth or 1072, minW, maxW)
		height = math.clamp(preferHeight or 506, minH, maxH)
		local pos = origin and positionWindow(origin.X, origin.Y, area)
			or Vector2.new(leftMargin + (maxW - width) / 2, (area.Y - height) / 2)
		p(window, pos.X, pos.Y, width, height)
		compact = touch or width < 752
		navWidth = compact and 0 or 200
		headerHeight = touch and 92 or 56
		local inset = compact and 14 or 20
		railX = navWidth + inset
		bodyW = width - railX - inset
		p(chrome, 0, 0, width, headerHeight)
		p(
			brand,
			desktopNavInset + navHeadingInset,
			(headerHeight - brandSize.Y.Offset) / 2,
			brandSize.X.Offset,
			brandSize.Y.Offset
		)
		brand.Visible = not compact
		local buttonSize = touch and 44 or 32
		local closeX = width - inset - buttonSize
		p(close, closeX, touch and 1 or 11, buttonSize, buttonSize)
		closeIcon.Position = UDim2.fromOffset((buttonSize - 16) / 2, (buttonSize - 16) / 2)
		p(browse, inset, touch and 1 or 11, buttonSize, buttonSize)
		browseIcon.Position = closeIcon.Position
		browse.Visible = compact
		local searchWidth = touch and (width - inset * 2) or compact and 158 or 214
		local searchX = touch and inset or closeX - searchWidth - 8
		local searchH = touch and 44 or 32
		local titleX = compact and (inset + buttonSize + 9) or railX
		title.TextSize = touch and 24 or compact and 26 or 29
		p(title, titleX, 0, (touch and closeX or searchX) - titleX - 12, touch and 46 or 54)
		p(search, searchX, touch and 46 or 11, searchWidth, searchH)
		p(searchIcon, 8, (searchH - 16) / 2, 16, 16)
		p(input, 29, 0, searchWidth - (touch and 55 or 78), searchH)
		p(clear, searchWidth - 25, (searchH - 24) / 2, 24, 24)
		p(shortcut, searchWidth - 54, (searchH - 20) / 2, 46, 20)
		p(headerRule, railX, headerHeight - 3, bodyW, 1)
		p(hairline, navWidth, 13, 1, height - 26)
		hairline.Visible = not compact
		local sideW = compact and width or navWidth
		p(side, 0, headerHeight, sideW, height - headerHeight - 8)
		side.Visible = not compact or browseOpen
		local pad = compact and 14 or desktopNavInset
		p(navigation, pad, 0, sideW - 2 * pad, math.max(1, height - headerHeight - 17))
		local bodyHeight = height - headerHeight - 13
		p(pages, railX, headerHeight, bodyW, bodyHeight)
		if live then
			live.layout(railX, headerHeight, bodyW, bodyHeight)
		end
		searchView.resize(railX, headerHeight, bodyW, bodyHeight)
		p(tail, railX, height - 29, bodyW, 17)
		p(resize, width - 23, height - 23, 22, 22)
		resize.Visible = not touch
		sidebarLayout()
		pageLayout()
		updateVisibility()
	end
	openDestination = function(page, item)
		C.close(false)
		input:ReleaseFocus()
		activePage = page
		destination = page == "Monsters & Bosses" and item or nil
		title.Text = caption(page)
		browseOpen = false
		for _, g in ipairs(navGroups) do
			for _, nav in ipairs(g.items) do
				local chosen = nav.name == page
				if chosen then
					g.open = true
				end
				nav.control:SetAttribute("Current", chosen)
				nav.mark.Visible = chosen
				nav.label.TextColor3 = chosen and u.white or u.copy
				nav.label.FontFace = u.fonts[chosen and "strong" or (touch and "body" or "medium")]
				nav.skin(chosen and u.selected or nil)
			end
		end
		if input.Text ~= "" then
			input.Text = ""
		end
		sidebarLayout()
		if live then
			updateVisibility()
			live.open(page, item)
		elseif activePage == "Monsters & Bosses" then
			local target
			for _, s in ipairs(sections) do
				if destination and destination.section == s.title then
					s.expanded = true
					target = s.root
					if destination.kind == "setting" then
						for _, row in ipairs(s.rows) do
							if row.name == destination.title then
								target = row.root
								break
							end
						end
					end
					break
				end
			end
			pageLayout()
			updateVisibility()
			local y = target
					and target.Position.Y.Offset + (target.Parent == canvas and 0 or target.Parent.Position.Y.Offset)
				or 0
			pages.CanvasPosition = Vector2.new(0, math.max(0, y - 24))
		else
			updateVisibility()
			searchView.open(page, item)
		end
	end
	C.bind(browse, function()
		browseOpen = not browseOpen
		layout()
	end)
	for _, g in ipairs(navGroups) do
		if g.heading then
			C.bind(g.heading, function()
				g.open = not g.open
				sidebarLayout(g)
			end)
		end
		for _, nav in ipairs(g.items) do
			C.bind(nav.control, function()
				openDestination(nav.name)
			end)
		end
	end
	for _, s in ipairs(sections) do
		C.bind(s.head, function()
			s.expanded = not s.expanded
			C.close(false)
			pageLayout(s)
		end)
	end
	local function updateTail()
		tail.Visible = pages.Visible
			and not touch
			and pages.CanvasSize.Y.Offset - pages.CanvasPosition.Y > pages.Size.Y.Offset + 3
	end
	pages:GetPropertyChangedSignal("CanvasSize"):Connect(updateTail)
	pages:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		if C.layer() and C.layer().Name == "Options" then
			C.close(false)
		end
		updateTail()
	end)
	input:GetPropertyChangedSignal("Text"):Connect(function()
		C.close(false)
		browseOpen = false
		searchView.search(input.Text)
		updateVisibility()
	end)
	local function beginGesture(io, moving)
		if touch or gesture or not host.Visible or io.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		settleEntrance()
		local start = window.AbsolutePosition - host.AbsolutePosition
		origin = start
		gesture = { pointer = io.Position, origin = start, w = width, h = height, moving = moving }
	end
	chrome.InputBegan:Connect(function(io)
		local function over(object)
			local pos, size, point = object.AbsolutePosition, object.AbsoluteSize, io.Position
			return object.Visible
				and point.X >= pos.X
				and point.X < pos.X + size.X
				and point.Y >= pos.Y
				and point.Y < pos.Y + size.Y
		end
		if not C.layer() and not (over(search) or over(close) or over(browse)) then
			beginGesture(io, true)
		end
	end)
	resize.InputBegan:Connect(function(io)
		beginGesture(io, false)
	end)
	local movement = UIS.InputChanged:Connect(function(io)
		if not gesture or io.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local delta = io.Position - gesture.pointer
		local area = host.AbsoluteSize
		if gesture.moving then
			origin = positionWindow(gesture.origin.X + delta.X, gesture.origin.Y + delta.Y, area)
			window.Position = UDim2.fromOffset(math.round(origin.X), math.round(origin.Y))
		else
			preferWidth = math.min(gesture.w + delta.X, area.X - gesture.origin.X - margin)
			preferHeight = math.min(gesture.h + delta.Y, area.Y - gesture.origin.Y - margin)
			layout()
		end
	end)
	local function finishGesture()
		local last = gesture
		gesture = nil
		if last and live and live.rememberBounds then
			local x, y = window.Position.X.Offset, window.Position.Y.Offset
			if width ~= last.w or height ~= last.h or x ~= last.origin.X or y ~= last.origin.Y then
				live.rememberBounds({ x = x, y = y, width = width, height = height })
			end
		end
	end
	local release = UIS.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 then
			finishGesture()
		end
	end)
	local blur = UIS.WindowFocusReleased:Connect(finishGesture)
	local function visible(node)
		while node and node ~= host do
			if node:IsA("GuiObject") and not node.Visible then
				return false
			end
			local scroller = node.Parent
			if scroller and scroller:IsA("ScrollingFrame") then
				local y, bottom = node.AbsolutePosition.Y, node.AbsolutePosition.Y + node.AbsoluteSize.Y
				local low, high = scroller.AbsolutePosition.Y, scroller.AbsolutePosition.Y + scroller.AbsoluteSize.Y
				if bottom <= low or y >= high then
					return false
				end
			end
			node = node.Parent
		end
		return node == host
	end
	local function tab(backward)
		local scope = C.layer() or window
		local focus = {}
		for _, item in ipairs(scope:GetDescendants()) do
			if item:IsA("GuiObject") and item.Selectable and visible(item) then
				table.insert(focus, item)
			end
		end
		if #focus == 0 then
			return
		end
		table.sort(focus, function(a, b)
			local aa, bb = a.AbsolutePosition, b.AbsolutePosition
			local ya, yb = math.floor(aa.Y / 11), math.floor(bb.Y / 11)
			if ya == yb then
				return aa.X < bb.X
			end
			return ya < yb
		end)
		local current = UIS:GetFocusedTextBox() or GuiService.SelectedObject
		local index = table.find(focus, current) or (backward and 1 or 0)
		local nextFocus = focus[(index + (backward and -2 or 0)) % #focus + 1]
		if nextFocus:IsA("TextBox") then
			nextFocus:CaptureFocus()
		elseif current and current:IsA("TextBox") then
			current:ReleaseFocus()
		end
		GuiService.SelectedObject = nextFocus
	end
	input.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			local item = searchView.first()
			if item then
				openDestination(item.page, item)
			end
		end
	end)
	local inputs = UIS.InputBegan:Connect(function(io)
		if not host.Visible then
			return
		end
		local k = io.KeyCode
		if
			k == Enum.KeyCode.F
			and (UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl))
		then
			C.close(false)
			input:CaptureFocus()
		elseif k == Enum.KeyCode.Escape then
			if not C.close(true) and searching() then
				input.Text = ""
			end
		elseif k == Enum.KeyCode.Return and input:IsFocused() then
			local item = searchView.first()
			if item then
				openDestination(item.page, item)
			end
		elseif k == Enum.KeyCode.Tab then
			tab(UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift))
		elseif not UIS:GetFocusedTextBox() then
			local focused = GuiService.SelectedObject
			if not focused or not focused:IsDescendantOf(C.layer() or window) or not visible(focused) then
				return
			end
			if (k == Enum.KeyCode.Left or k == Enum.KeyCode.Right) and C.sliders[focused] then
				C.sliders[focused](k == Enum.KeyCode.Left and -1 or 1)
			elseif k == Enum.KeyCode.Return and C.keys[focused] then
				C.keys[focused]()
			end
		end
	end)
	gui.Destroying:Connect(function()
		movement:Disconnect()
		release:Disconnect()
		blur:Disconnect()
		inputs:Disconnect()
	end)
	host:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	if live then
		live.attach(gui, window, C, u, function(visible)
			host.Visible = visible
			if visible and firstReveal then
				firstReveal = false
				if not GuiService.ReducedMotionEnabled then
					entryTarget = window.Position
					window.Position = entryTarget + UDim2.fromOffset(0, 10)
					u.animate(window, "Entrance", 0.24, { Position = entryTarget })
				end
			elseif not visible then
				settleEntrance()
				finishGesture()
				input:ReleaseFocus()
				C.close(false)
			end
		end, function(page)
			if page ~= activePage then
				openDestination(page)
			end
		end, function(bounds)
			if not touch and Menu.validBounds(bounds) then
				preferWidth, preferHeight = bounds.width, bounds.height
				origin = Vector2.new(bounds.x, bounds.y)
				layout()
			end
		end)
		title.Text = caption(activePage)
	end
	gui.Parent = pg
	layout()
	return gui
end
return Menu

end)(), (function()
local neowise = {}

function neowise.formatCaption(text)
	return (text:gsub("%f[%w]%l", string.upper))
end

neowise.gs = {}

neowise.theme = {
	background = Color3.fromRGB(22, 23, 25),
	inspector = Color3.fromRGB(30, 31, 34),
	button_background = Color3.fromRGB(40, 42, 46),
	accent = Color3.fromRGB(34, 36, 39),
	text = Color3.fromRGB(221, 224, 228),
	text_hover = Color3.fromRGB(255, 255, 255),
	text_title = Color3.fromRGB(206, 209, 215),
	text_secondary = Color3.fromRGB(157, 162, 171),
	text_dim = Color3.fromRGB(250, 250, 250),
	separator = Color3.fromRGB(71, 75, 81),
	hairline = Color3.fromRGB(48, 50, 55),
	switch_off = Color3.fromRGB(59, 62, 68),
	switch_knob_off = Color3.fromRGB(153, 158, 168),
}

neowise.fonts = {
	Inter_Regular = Font.new("rbxassetid://12187365364", Enum.FontWeight.Regular, Enum.FontStyle.Normal),
	Inter_Medium = Font.new("rbxassetid://12187365364", Enum.FontWeight.Medium, Enum.FontStyle.Normal),
	Inter_SemiBold = Font.new("rbxassetid://12187365364", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal),
	Inter_Bold = Font.new("rbxassetid://12187365364", Enum.FontWeight.Bold, Enum.FontStyle.Normal),
}

neowise.icons = {
	arrow = "rbxassetid://87945610246816",
	arrow_white = "rbxassetid://114982778065358",
	home = "rbxassetid://101200119141684",
	farm = "rbxassetid://98468883920281",
	tokens = "rbxassetid://120161860287483",
	convert = "rbxassetid://128818707335394",
	sprouts = "rbxassetid://106276112840593",
	puffshrooms = "rbxassetid://103951583199082",
	planters = "rbxassetid://75635149228058",
	monsters = "rbxassetid://129640727843651",
	monsters_timers = "rbxassetid://76238972196430",
	challenges = "rbxassetid://87465123962474",
	quests = "rbxassetid://100982721820924",
	badges = "rbxassetid://125183607086156",
	hive_editor = "rbxassetid://108614571815180",
	toys = "rbxassetid://128739091501140",
	boosters = "rbxassetid://127555674548811",
	dispensers = "rbxassetid://134609220029065",
	memory_match = "rbxassetid://89838213736875",
	wind_shrine = "rbxassetid://76358308622004",
	stickers = "rbxassetid://90178883010761",
	config = "rbxassetid://109512863736133",
	debug = "rbxassetid://127122659606543",
}

setmetatable(neowise.gs, {
	__index = function(_, service)
		return game:GetService(service)
	end,
	__newindex = function(t, i)
		t[i] = nil
		return
	end,
})

local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local fieldsIcons = game:GetService("ReplicatedStorage")

function neowise:Create(class, properties)
	local object = Instance.new(class)

	for prop, val in next, properties do
		object[prop] = val
	end

	return object
end

local function windowBounds(viewportWidth, viewportHeight, scale, touch, width, height)
	local margin = touch and 8 or 16
	local maxWidth = math.max(1, viewportWidth - 2 * margin)
	local maxHeight = math.max(1, viewportHeight - 2 * margin)
	local minWidth = math.min(maxWidth, 620 * scale)
	local minHeight = math.min(maxHeight, 360 * scale)
	return math.max(minWidth, math.min(maxWidth, width or (touch and maxWidth or viewportWidth * 0.78))),
		math.max(minHeight, math.min(maxHeight, height or viewportHeight * (touch and 0.94 or 0.88))),
		margin
end

local function layoutMode(width, sidebarWidth, scale, inspectorWidth, largeText, touch, compactWidth)
	local compact = width <= (compactWidth or (touch and 820 or 650)) * scale
	local sidebar = compact and 0 or sidebarWidth
	local docked = inspectorWidth > 0
		and not compact
		and not largeText
		and width - sidebar - inspectorWidth - 8 * scale >= 560 * scale
	return compact, sidebar, docked
end

local function textValue(value)
	return value == nil and "" or tostring(value)
end

local function dropdownMetrics(scale, touch)
	local optionHeight = (touch and 44 or 24) * scale
	return (touch and 112 or 104) * scale, (touch and 148 or 126) * scale, optionHeight, optionHeight * 2.5
end

local function menuScale(scale, skin, touch)
	if skin and not touch then
		return 1
	end
	return math.max(touch and 1 or 0.9, math.min(1.25, scale or 1))
end

function neowise.new(gprojectName, gprojectVersion, scale, skin)
	local neowiseObject = {}
	local self2 = neowiseObject

	if not neowise.gs["RunService"]:IsStudio() then
		repeat
			task.wait()
		until neowise.gs["CoreGui"]
	end

	local isStudio = neowise.gs["RunService"]:IsStudio()
	local guiPath = isStudio and neowise.gs["Players"].LocalPlayer:WaitForChild("PlayerGui") or neowise.gs["CoreGui"]
	local isMobile = UserInputService.TouchEnabled
		and (not UserInputService.KeyboardEnabled or UserInputService.PreferredInput == Enum.PreferredInput.Touch)
	local desktopSkin = skin and not isMobile
	local SCALE = menuScale(scale, skin, isMobile)
	local playerGui = isMobile and neowise.gs.Players.LocalPlayer:WaitForChild("PlayerGui")
	local sidebarWidth = (skin and 160 or 165) * SCALE
	local compactWidth = skin and (isMobile and 680 or 650) or nil
	local navInset = 12 * SCALE
	local pageInset = (skin and 12 or (isMobile and 16 or 24)) * SCALE
	local columnGutter = (skin and 8 or (isMobile and 16 or 24)) * SCALE
	local pageTop = (skin and 8 or (isMobile and 4 or 12)) * SCALE
	local pageBottom = 8 * SCALE
	local headerHeight = (skin and 48 or (isMobile and 52 or 60)) * SCALE
	local scrollHeightInset = headerHeight + pageBottom
	local rowHeight = ((isMobile or desktopSkin) and 44 or 28) * SCALE
	local sectionHeight = ((isMobile or desktopSkin) and 44 or 28) * SCALE
	local controlText = (isMobile and 15 or (desktopSkin and skin.desktop.bodyText or 13)) * SCALE
	local sectionGap = (skin and 9 or (isMobile and 12 or 20)) * SCALE
	local dropdownWidth, optionListWidth, optionHeight, optionListLimit = dropdownMetrics(SCALE, isMobile)
	local connections = {}
	local sliderKeys = {}
	local keyboardActions = setmetatable({}, { __mode = "k" })
	self2.Scale = SCALE
	self2.Touch = isMobile

	local function tweenInfo(seconds)
		return TweenInfo.new(GuiService.ReducedMotionEnabled and 0 or seconds, Enum.EasingStyle.Quad)
	end

	local function largeText()
		return GuiService.PreferredTextSize.Name == "Largest" or GuiService.PreferredTextSize.Name == "Larger"
	end

	local function track(connection)
		table.insert(connections, connection)
		return connection
	end

	function self2:BindActivation(button, callback)
		keyboardActions[button] = callback
		button.Activated:Connect(callback)
	end

	if guiPath:FindFirstChild("neowiseUI") then
		guiPath:FindFirstChild("neowiseUI"):Destroy()
	end

	local projectName, projectVersion
	if gprojectName then
		projectName = gprojectName
	end
	if gprojectVersion then
		projectVersion = gprojectVersion
	end

	local tweenCooldown = false
	local toggled = true
	local firstCategory = true
	local previousOrientation
	local landscape = Enum.ScreenOrientation.LandscapeSensor

	local function setLandscape(enabled)
		if not playerGui then
			return
		end
		if enabled and previousOrientation == nil then
			previousOrientation = playerGui.ScreenOrientation
			playerGui.ScreenOrientation = landscape
		elseif not enabled and previousOrientation ~= nil then
			local restore = previousOrientation
			previousOrientation = nil
			if playerGui.ScreenOrientation == landscape then
				playerGui.ScreenOrientation = restore
			end
		end
	end
	if playerGui then
		track(playerGui:GetPropertyChangedSignal("ScreenOrientation"):Connect(function()
			if previousOrientation ~= nil and playerGui.ScreenOrientation ~= landscape then
				previousOrientation = playerGui.ScreenOrientation
				playerGui.ScreenOrientation = landscape
			end
		end))
	end

	local studioReady = not skin
	local function setVisible(visible)
		visible = visible and studioReady
		toggled = visible
		self2.container.Visible = visible
		self2.modal.Modal = visible
		setLandscape(visible)
	end
	if skin then
		function self2:SetVisible(visible)
			setVisible(visible)
		end
		function self2:FinishLoading()
			studioReady = true
			setVisible(true)
		end
	end

	local neowiseData
	neowiseData = {
		UpConnection = nil,
		ToggleKey = Enum.KeyCode.Home,
	}

	local function setUpDragging(dragHandle, targetFrame, callback)
		local dragging = false
		local dragStartInputPos
		local frameStartPos
		local touchConnection = nil

		local function updatePosition(newPos)
			if not dragging then
				return
			end
			local delta = newPos - dragStartInputPos
			targetFrame.Position = UDim2.new(
				frameStartPos.X.Scale,
				frameStartPos.X.Offset + delta.X,
				frameStartPos.Y.Scale,
				frameStartPos.Y.Offset + delta.Y
			)
		end

		dragHandle.InputBegan:Connect(function(input)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				dragging = true
				dragStartInputPos = input.Position
				frameStartPos = targetFrame.Position

				if input.UserInputType == Enum.UserInputType.Touch then
					if touchConnection then
						touchConnection:Disconnect()
					end
					touchConnection = input.Changed:Connect(function()
						if not dragging then
							return
						end

						if input.UserInputState == Enum.UserInputState.Change then
							updatePosition(input.Position)
						elseif input.UserInputState == Enum.UserInputState.End then
							dragging = false
							if touchConnection then
								touchConnection:Disconnect()
								touchConnection = nil
							end
							if callback then
								callback()
							end
						end
					end)
				end
			end
		end)

		dragHandle.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = false
				if callback then
					callback()
				end
			end
		end)

		track(UserInputService.InputChanged:Connect(function(input)
			if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
				updatePosition(input.Position)
			end
		end))

		dragHandle.Active = true
		dragHandle.Selectable = false
	end

	function self2.ChangeToggleKey(key)
		neowiseData.ToggleKey = key

		if neowiseData.UpConnection then
			neowiseData.UpConnection:Disconnect()
		end

		neowiseData.UpConnection = UserInputService.InputBegan:Connect(function(input, processed)
			if
				input.KeyCode == neowiseData.ToggleKey
				and not processed
				and not UserInputService:GetFocusedTextBox()
				and not tweenCooldown
			then
				tweenCooldown = true
				setVisible(not toggled)
				tweenCooldown = false
			end
		end)
	end

	function self2.DestroyUI()
		self2.userinterface:Destroy()
	end

	self2.userinterface = neowise:Create("ScreenGui", {
		Name = "neowiseUI",
		ZIndexBehavior = Enum.ZIndexBehavior.Global,
		ResetOnSpawn = false,
		DisplayOrder = 20,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	})
	self2.userinterface.Destroying:Connect(function()
		setLandscape(false)
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
		if neowiseData.UpConnection then
			neowiseData.UpConnection:Disconnect()
		end
	end)

	self2.container = neowise:Create("ImageLabel", {
		Name = "Container",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 0,
		BackgroundColor3 = neowise.theme.background,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0.5, 0.5),
		Visible = true,
		ZIndex = 2,
		ImageTransparency = 1,
	})

	neowise:Create("UICorner", {
		CornerRadius = UDim.new(0, (skin and 11 or 18) * SCALE),
		Parent = self2.container,
	})
	neowise:Create("UIStroke", {
		Color = neowise.theme.separator,
		Transparency = 0.25,
		Thickness = 1,
		Parent = self2.container,
	})

	local desiredWidth, desiredHeight, externalLayout
	local function sizeWindow()
		if externalLayout then
			return
		end
		local viewport = self2.userinterface.AbsoluteSize
		if viewport.X < 1 or viewport.Y < 1 then
			return
		end
		local availableHeight = viewport.Y
		if UserInputService.OnScreenKeyboardVisible and UserInputService:GetFocusedTextBox() then
			local keyboard = UserInputService.OnScreenKeyboardPosition.Y - self2.userinterface.AbsolutePosition.Y
			if keyboard > 0 then
				availableHeight = math.min(availableHeight, keyboard)
			end
		end
		local width, height, margin = windowBounds(
			viewport.X,
			availableHeight,
			SCALE,
			isMobile,
			desiredWidth or (skin and not isMobile and viewport.X * 0.8 or nil),
			desiredHeight or (skin and not isMobile and availableHeight * 0.93 or nil)
		)
		local position = self2.container.Position
		local centerX = position.X.Scale * viewport.X + position.X.Offset
		local centerY = position.Y.Scale * viewport.Y + position.Y.Offset
		self2.container.Size = UDim2.fromOffset(width, height)
		self2.container.Position = UDim2.new(
			0.5,
			math.clamp(centerX, width / 2 + margin, math.max(width / 2 + margin, viewport.X - width / 2 - margin))
				- viewport.X / 2,
			0.5,
			math.clamp(
				centerY,
				height / 2 + margin,
				math.max(height / 2 + margin, availableHeight - height / 2 - margin)
			) - viewport.Y / 2
		)
	end
	self2.userinterface:GetPropertyChangedSignal("AbsoluteSize"):Connect(sizeWindow)

	local function reveal(object)
		local scroll = object:FindFirstAncestorWhichIsA("ScrollingFrame")
		while scroll and scroll:IsDescendantOf(self2.container) do
			local top = object.AbsolutePosition.Y - scroll.AbsolutePosition.Y
			local bottom = top + object.AbsoluteSize.Y
			local offset = 0
			if top < 0 then
				offset = top - 4
			elseif bottom > scroll.AbsoluteWindowSize.Y then
				offset = bottom - scroll.AbsoluteWindowSize.Y + 4
			end
			if offset ~= 0 then
				scroll.CanvasPosition =
					Vector2.new(scroll.CanvasPosition.X, math.max(0, scroll.CanvasPosition.Y + offset))
			end
			scroll = scroll:FindFirstAncestorWhichIsA("ScrollingFrame")
		end
	end

	local keyboardWasVisible = false
	local function onKeyboardChange()
		local focused = UserInputService:GetFocusedTextBox()
		local keyboardVisible = UserInputService.OnScreenKeyboardVisible
			and focused
			and focused:IsDescendantOf(self2.container)
		if keyboardVisible or keyboardWasVisible then
			sizeWindow()
		end
		keyboardWasVisible = keyboardVisible
		if focused and focused:IsDescendantOf(self2.container) then
			task.defer(function()
				if focused.Parent and focused:IsFocused() then
					reveal(focused)
				end
			end)
		end
	end
	track(UserInputService:GetPropertyChangedSignal("OnScreenKeyboardPosition"):Connect(onKeyboardChange))
	track(UserInputService:GetPropertyChangedSignal("OnScreenKeyboardVisible"):Connect(onKeyboardChange))

	local header = neowise:Create("Frame", {
		Name = "Header",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, headerHeight),
		ZIndex = 3,
		Parent = self2.container,
	})
	if not isMobile then
		setUpDragging(header, self2.container, sizeWindow)
	end

	local pageTitle = neowise:Create("TextLabel", {
		Name = "PageTitle",
		BackgroundTransparency = 1,
		FontFace = neowise.fonts.Inter_Bold,
		Text = "",
		TextColor3 = neowise.theme.text_dim,
		TextSize = (isMobile and 21 or 26) * SCALE,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 4,
		Parent = header,
	})
	local headerRule = neowise:Create("Frame", {
		Name = "HeaderRule",
		BackgroundColor3 = neowise.theme.hairline,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = header,
	})
	local navigation = neowise:Create("TextButton", {
		Name = "Browse",
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(64 * SCALE, 44 * SCALE),
		Position = UDim2.new(0, pageInset, 0.5, 0),
		BackgroundTransparency = 1,
		FontFace = neowise.fonts.Inter_SemiBold,
		Text = "Browse",
		TextColor3 = neowise.theme.text,
		TextSize = 14 * SCALE,
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = false,
		ZIndex = 5,
		Parent = header,
	})
	local hide = (isMobile or skin)
		and neowise:Create("TextButton", {
			Name = "Hide",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -pageInset, 0.5, 0),
			Size = UDim2.fromOffset(44 * SCALE, 44 * SCALE),
			BackgroundTransparency = 1,
			FontFace = neowise.fonts.Inter_SemiBold,
			Text = skin and "" or "Hide",
			TextColor3 = neowise.theme.text,
			TextSize = 14 * SCALE,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 5,
			Parent = header,
		})
	if hide then
		self2:BindActivation(hide, function()
			setVisible(false)
		end)
	end

	if not isMobile then
		local handle = neowise:Create("TextButton", {
			Name = "ResizeHandle",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.fromScale(1, 1),
			Size = UDim2.fromOffset(16 * SCALE, 16 * SCALE),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			ZIndex = 80,
			Parent = self2.container,
		})
		for i = 1, 2 do
			neowise:Create("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset((i == 1 and 10 or 5) * SCALE, 1),
				Position = UDim2.new(1, -(i == 1 and 7 or 4) * SCALE, 1, -(i == 1 and 7 or 4) * SCALE),
				Rotation = -45,
				BackgroundColor3 = neowise.theme.text_title,
				BorderSizePixel = 0,
				ZIndex = 80,
				Parent = handle,
			})
		end
		local startPosition, startSize, startCorner
		handle.MouseButton1Down:Connect(function()
			startPosition = UserInputService:GetMouseLocation()
			startSize = self2.container.AbsoluteSize
			startCorner = self2.container.AbsolutePosition - self2.userinterface.AbsolutePosition
		end)
		track(UserInputService.InputChanged:Connect(function(input)
			if startPosition and input.UserInputType == Enum.UserInputType.MouseMovement then
				local delta = UserInputService:GetMouseLocation() - startPosition
				desiredWidth = startSize.X + delta.X
				desiredHeight = startSize.Y + delta.Y
				local viewport = self2.userinterface.AbsoluteSize
				local width, height = windowBounds(viewport.X, viewport.Y, SCALE, false, desiredWidth, desiredHeight)
				self2.container.Position = UDim2.fromOffset(startCorner.X + width / 2, startCorner.Y + height / 2)
				sizeWindow()
			end
		end))
		track(UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				startPosition = nil
			end
		end))
	end

	self2.mobileToggle = coroutine.wrap(function()
		local button = neowise:Create("TextButton", {
			Name = "Toggle",
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 0.5,
			BackgroundColor3 = neowise.theme.background,
			Size = UDim2.fromOffset(44 * SCALE, 44 * SCALE),
			Position = UDim2.new(1, -128, 0, 128),
			Text = "",
			ZIndex = 2,
		})

		neowise:Create("UICorner", {
			CornerRadius = UDim.new(0, 10 * SCALE),
			Parent = button,
		})

		neowise:Create("ImageLabel", {
			Name = "Icon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(0.7, 0.7),
			Position = UDim2.fromScale(0.5, 0.5),
			Image = "rbxassetid://86177069340691",
			ZIndex = 2,
			Parent = button,
		})

		return button
	end)()

	self2.mobileToggle.Activated:Connect(function()
		setVisible(true)
	end)
	self2.container:GetPropertyChangedSignal("Visible"):Connect(function()
		toggled = self2.container.Visible
		self2.mobileToggle.Visible = not toggled
		setLandscape(toggled)
	end)

	self2.modal = neowise:Create("TextButton", {
		Text = "",
		Transparency = 1,
		Modal = true,
	})
	self2.modal.Parent = self2.userinterface

	self2.tip = coroutine.wrap(function()
		local tip = neowise:Create("Frame", {
			Name = "Tip",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(sidebarWidth, headerHeight),
			ZIndex = 4,
		})
		if skin then
			return tip
		end

		neowise:Create("UIPadding", {
			PaddingLeft = UDim.new(0, navInset + 8 * SCALE),
			Parent = tip,
		})

		local iconLabel = neowise:Create("ImageLabel", {
			Name = "Icon",
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(18 * SCALE, 18 * SCALE),
			Position = UDim2.fromScale(0, 0.5),
			Image = "rbxassetid://86177069340691",
			ZIndex = 4,
		})

		local titleLabel = neowise:Create("TextLabel", {
			Name = "Title",
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(72 * SCALE, 15 * SCALE),
			Position = UDim2.new(0, 28 * SCALE, 0.5, -8 * SCALE),
			Text = projectName,
			FontFace = neowise.fonts.Inter_SemiBold,
			TextColor3 = Color3.new(1, 1, 1),
			TextSize = 17 * SCALE,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 4,
		})

		local versionLabel = neowise:Create("TextLabel", {
			Name = "Version",
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(72 * SCALE, 15 * SCALE),
			Position = UDim2.new(0, 28 * SCALE, 0.5, 8 * SCALE),
			Text = projectVersion or "",
			FontFace = neowise.fonts.Inter_Regular,
			TextColor3 = neowise.theme.text_secondary,
			TextSize = 11 * SCALE,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 4,
		})

		iconLabel.Parent = tip
		titleLabel.Parent = tip
		versionLabel.Parent = tip

		return tip
	end)()

	self2.sidebar = neowise:Create("ScrollingFrame", {
		Name = "Sidebar",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, headerHeight),
		ZIndex = 2,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	neowise:Create("UIPadding", {
		PaddingBottom = UDim.new(0, 16 * SCALE),
		PaddingLeft = UDim.new(0, navInset),
		PaddingRight = UDim.new(0, navInset),
		PaddingTop = UDim.new(0, pageTop),
		Parent = self2.sidebar,
	})

	neowise:Create("UIListLayout", {
		Padding = UDim.new(0, 12 * SCALE),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = self2.sidebar,
	})

	self2.categories = neowise:Create("Frame", {
		Name = "Categories",
		AnchorPoint = Vector2.new(1, 0),
		ClipsDescendants = true,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -sidebarWidth, 1, -scrollHeightInset),
		Position = UDim2.new(1, 0, 0, headerHeight),
		ZIndex = 2,
	})
	local compact, navigationOpen, inspectorWidth = false, false, 0
	local activeTab
	local function layoutWindow()
		if externalLayout then
			return
		end
		local width = self2.container.AbsoluteSize.X
		local narrow, rail = layoutMode(width, sidebarWidth, SCALE, 0, largeText(), isMobile, compactWidth)
		if narrow ~= compact then
			navigationOpen = false
		end
		compact = narrow
		local inset = rail + pageInset
		local offset = inset + (compact and 76 * SCALE or 0)
		local rightPadding = pageInset + inspectorWidth + ((isMobile or skin) and 56 * SCALE or 0)
		pageTitle.Position = UDim2.fromOffset(offset, 0)
		pageTitle.Size = UDim2.new(1, -offset - rightPadding, 1, 0)
		pageTitle.Text = navigationOpen and "Navigation" or (activeTab and activeTab.container.Name or "")
		headerRule.Position = UDim2.new(0, inset, 1, -1)
		headerRule.Size = UDim2.new(1, -inset - inspectorWidth - pageInset, 0, 1)
		self2.tip.Visible = not compact
		navigation.Visible = compact
		navigation.Text = navigationOpen and "Back" or "Browse"
		self2.sidebar.Visible = not compact or navigationOpen
		self2.sidebar.Size = UDim2.new(compact and 1 or 0, compact and 0 or sidebarWidth, 1, -scrollHeightInset)
		self2.categories.Visible = not navigationOpen
		self2.categories.Size = UDim2.new(1, -rail - inspectorWidth, 1, -scrollHeightInset)
		self2.categories.Position = UDim2.new(1, -inspectorWidth, 0, headerHeight)
	end

	function self2:GetLayout(popupWidth)
		return layoutMode(
			self.container.AbsoluteSize.X,
			externalLayout and 0 or sidebarWidth,
			SCALE,
			not externalLayout and popupWidth or 0,
			largeText(),
			isMobile,
			compactWidth
		)
	end

	function self2:AttachStudioMenu(window)
		externalLayout = true
		header.Visible = false
		self.tip.Visible = false
		self.sidebar.Visible = false
		self.container.BackgroundTransparency = 1
		self.container:FindFirstChildWhichIsA("UIStroke").Enabled = false
		self.container.AnchorPoint = Vector2.zero
		self.container.Position = UDim2.fromOffset(0, 0)
		self.container.Size = UDim2.fromScale(1, 1)
		self.container.ZIndex = 0
		self.container.Active = false
		local grip = self.container:FindFirstChild("ResizeHandle")
		if grip then
			grip.Visible = false
		end
		self.container.Parent = window
	end

	function self2:SetInspectorWidth(width)
		if inspectorWidth ~= width then
			inspectorWidth = width
			layoutWindow()
		end
	end
	self2.container:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutWindow)
	self2:BindActivation(navigation, function()
		navigationOpen = not navigationOpen
		layoutWindow()
	end)

	local outline = neowise:Create("Frame", {
		Name = "FocusOutline",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	})
	neowise:Create("UICorner", { CornerRadius = UDim.new(0, 5 * SCALE), Parent = outline })
	neowise:Create("UIStroke", { Color = neowise.theme.text_dim, Thickness = 1.5, Parent = outline })
	self2.container.DescendantAdded:Connect(function(object)
		if object:IsA("GuiButton") or object:IsA("TextBox") then
			object.SelectionImageObject = outline
		end
	end)
	self2.userinterface.Destroying:Connect(function()
		outline:Destroy()
	end)

	local function canFocus(object)
		if not object:IsDescendantOf(self2.container) then
			return false
		end
		while object ~= self2.container do
			if
				object:IsA("GuiObject") and (not object.Visible or not object.Interactable or object.AbsoluteSize.Y < 1)
			then
				return false
			end
			object = object.Parent
		end
		return true
	end

	local function moveFocus(backward)
		local objects = {}
		local function collect(scope)
			for _, object in ipairs(scope:GetDescendants()) do
				if (object:IsA("GuiButton") or object:IsA("TextBox")) and object.Selectable and canFocus(object) then
					table.insert(objects, object)
				end
			end
		end
		local scope = self2.FocusScope
		if scope and scope.Visible then
			collect(scope)
		else
			if navigation.Visible then
				table.insert(objects, navigation)
			end
			if hide then
				table.insert(objects, hide)
			end
			collect(self2.sidebar)
			if activeTab then
				collect(activeTab.container)
			end
		end
		if #objects == 0 then
			return
		end
		local focused = UserInputService:GetFocusedTextBox()
		local current = table.find(objects, focused or GuiService.SelectedObject) or (backward and 1 or 0)
		local nextObject = objects[(current - 1 + (backward and -1 or 1)) % #objects + 1]
		if focused then
			focused:ReleaseFocus()
		end
		GuiService.SelectedObject = nextObject
		reveal(nextObject)
	end

	track(UserInputService.InputBegan:Connect(function(input)
		if not self2.container.Visible then
			return
		end
		local focused = UserInputService:GetFocusedTextBox()
		if input.KeyCode == Enum.KeyCode.Tab and (not focused or canFocus(focused)) then
			moveFocus(
				UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
					or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
			)
			return
		end
		local selected = GuiService.SelectedObject
		if focused or not selected or not canFocus(selected) then
			return
		end
		local adjust = sliderKeys[selected]
		if adjust and (input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.Right) then
			adjust(input.KeyCode == Enum.KeyCode.Right and 1 or -1)
		elseif input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
			local action = keyboardActions[selected]
			if selected:IsA("TextBox") then
				selected:CaptureFocus()
			elseif action then
				action()
			end
		end
	end))

	neowise:Create("UIPageLayout", {
		Padding = UDim.new(0, 10 * SCALE),
		FillDirection = Enum.FillDirection.Vertical,
		Animated = false,
		ScrollWheelInputEnabled = false,
		TouchInputEnabled = false,
		GamepadInputEnabled = false,
		EasingStyle = Enum.EasingStyle.Quad,
		EasingDirection = Enum.EasingDirection.InOut,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = self2.categories,
	})

	local categoryHeight = (isMobile and 44 or 20) * SCALE

	function self2:Category(name)
		local category = {
			closed = false,
		}

		category.button = neowise:Create("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, categoryHeight),
			ZIndex = 2,
			Parent = self2.sidebar,
		})
		category.button.ClipsDescendants = true

		category.container = neowise:Create("Frame", {
			Name = "Container",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, categoryHeight),
			Size = UDim2.fromScale(1, 0),
			ZIndex = 2,
			Parent = category.button,
		})

		local containerLayout = neowise:Create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = category.container,
		})

		neowise:Create("UIPadding", {
			PaddingTop = UDim.new(0, 2 * SCALE),
			Parent = category.container,
		})

		local buttonTitle = neowise:Create("TextButton", {
			Name = "Title",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, categoryHeight),
			Text = "",
			ZIndex = 2,
			Parent = category.button,
		})

		neowise:Create("UICorner", {
			CornerRadius = UDim.new(0, 10 * SCALE),
			Parent = buttonTitle,
		})

		neowise:Create("UIPadding", {
			PaddingLeft = UDim.new(0, 8 * SCALE),
			PaddingRight = UDim.new(0, 8 * SCALE),
			Parent = buttonTitle,
		})

		neowise:Create("ImageLabel", {
			Name = "Arrow",
			AnchorPoint = Vector2.new(1, 0.5),
			BackgroundTransparency = 1,
			Position = UDim2.fromScale(1, 0.5),
			Size = UDim2.fromOffset(10 * SCALE, 5 * SCALE),
			Image = neowise.icons.arrow_white,
			ImageColor3 = neowise.theme.text_secondary,
			ZIndex = 2,
			Parent = buttonTitle,
		})

		neowise:Create("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, -16 * SCALE, 1, 0),
			FontFace = neowise.fonts.Inter_SemiBold,
			Text = neowise.formatCaption(name),
			TextColor3 = neowise.theme.text_secondary,
			TextSize = (isMobile and 14 or 12) * SCALE,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 2,
			Parent = buttonTitle,
		})

		containerLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			if not category.closed then
				local newSize = containerLayout.AbsoluteContentSize.Y + categoryHeight + 2 * SCALE
				neowise.gs["TweenService"]
					:Create(category.button, tweenInfo(0.2), { Size = UDim2.new(1, 0, 0, newSize) })
					:Play()
			end
		end)

		local function handleButtonPress()
			category.closed = not category.closed

			if category.closed then
				neowise.gs["TweenService"]
					:Create(buttonTitle.Arrow, tweenInfo(0.2), {
						Rotation = 90,
					})
					:Play()
				neowise.gs["TweenService"]
					:Create(category.button, tweenInfo(0.2), { Size = UDim2.new(1, 0, 0, categoryHeight) })
					:Play()
			else
				neowise.gs["TweenService"]
					:Create(buttonTitle.Arrow, tweenInfo(0.2), {
						Rotation = 0,
					})
					:Play()
				local newSize = containerLayout.AbsoluteContentSize.Y + categoryHeight + 2 * SCALE
				neowise.gs["TweenService"]
					:Create(category.button, tweenInfo(0.2), { Size = UDim2.new(1, 0, 0, newSize) })
					:Play()
			end
		end

		self2:BindActivation(buttonTitle, handleButtonPress)

		function category:Tab(name, texture)
			local tab = { sections = {}, counts = { L = 0, R = 0 } }

			tab.button = neowise:Create("TextButton", {
				Name = name,
				BackgroundTransparency = 1,
				BackgroundColor3 = neowise.theme.accent,
				AutoButtonColor = false,
				Size = UDim2.new(1, 0, 0, rowHeight),
				Text = "",
				ZIndex = 2,
				Parent = category.container,
			})
			neowise:Create("UICorner", { CornerRadius = UDim.new(0, 7 * SCALE), Parent = tab.button })
			local activeMark = neowise:Create("Frame", {
				Name = "ActiveMark",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.fromOffset(2 * SCALE, 12 * SCALE),
				BackgroundColor3 = neowise.theme.text_dim,
				BorderSizePixel = 0,
				Visible = false,
				ZIndex = 3,
				Parent = tab.button,
			})
			neowise:Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = activeMark })

			neowise:Create("ImageLabel", {
				Name = "Icon",
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundTransparency = 1,
				Position = UDim2.new(0, 8 * SCALE, 0.5, 0),
				Size = UDim2.fromOffset(14 * SCALE, 14 * SCALE),
				Image = texture or neowise.icons.home,
				ImageColor3 = neowise.theme.text_secondary,
				ZIndex = 2,
				Parent = tab.button,
			})

			neowise:Create("TextLabel", {
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundTransparency = 1,
				Position = UDim2.new(0, 28 * SCALE, 0.5, 0),
				Size = UDim2.new(1, -34 * SCALE, 1, 0),
				FontFace = neowise.fonts.Inter_Medium,
				Text = neowise.formatCaption(name),
				TextColor3 = neowise.theme.text,
				TextSize = (isMobile and 15 or 12) * SCALE,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextWrapped = true,
				ZIndex = 2,
				Parent = tab.button,
			})

			tab.container = neowise:Create("ScrollingFrame", {
				Name = name,
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.fromScale(0, 0),
				ScrollBarThickness = 0,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ZIndex = 2,
				Parent = self2.categories,
			})

			tab.hider = neowise:Create("Frame", {
				Name = "Hider",
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				BackgroundColor3 = neowise.theme.background,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 5,
				Parent = tab.container,
			})

			if name == "Console" or name == "Debug Console" then
				tab.consoleFrame = neowise:Create("Frame", {
					Name = "ConsoleFrame",
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 1),
					ZIndex = 2,
					Parent = tab.container,
				})

				neowise:Create("UIPadding", {
					PaddingBottom = UDim.new(0, 16 * SCALE),
					PaddingLeft = UDim.new(0, 16 * SCALE),
					PaddingRight = UDim.new(0, 16 * SCALE),
					PaddingTop = UDim.new(0, 16 * SCALE),
					Parent = tab.consoleFrame,
				})

				tab.consoleLog = neowise:Create("ScrollingFrame", {
					Name = "ConsoleLog",
					BackgroundColor3 = neowise.theme.accent,
					BorderSizePixel = 0,
					Size = UDim2.fromScale(1, 1),
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					CanvasSize = UDim2.fromScale(0, 0),
					ScrollBarThickness = 0,
					ScrollingDirection = Enum.ScrollingDirection.Y,
					ZIndex = 2,
					Parent = tab.consoleFrame,
				})

				neowise:Create("UICorner", {
					CornerRadius = UDim.new(0, 10 * SCALE),
					Parent = tab.consoleLog,
				})

				neowise:Create("UIPadding", {
					PaddingBottom = UDim.new(0, 8 * SCALE),
					PaddingLeft = UDim.new(0, 8 * SCALE),
					PaddingRight = UDim.new(0, 8 * SCALE),
					PaddingTop = UDim.new(0, 8 * SCALE),
					Parent = tab.consoleLog,
				})

				neowise:Create("UIListLayout", {
					Padding = UDim.new(0, 2 * SCALE),
					SortOrder = Enum.SortOrder.LayoutOrder,
					Parent = tab.consoleLog,
				})

				function tab:AddLog(message, color, timestamp)
					local logEntry = neowise:Create("TextLabel", {
						Name = "LogEntry",
						BackgroundTransparency = 1,
						Size = UDim2.new(1, 0, 0, (desktopSkin and 22 or 16) * SCALE),
						AutomaticSize = Enum.AutomaticSize.Y,
						FontFace = neowise.fonts.Inter_Regular,
						Text = (timestamp or os.date("[%H:%M:%S]")) .. " " .. message,
						TextColor3 = color or neowise.theme.text,
						TextSize = (desktopSkin and 18 or 11) * SCALE,
						LineHeight = desktopSkin and 1.1 or 1,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextYAlignment = Enum.TextYAlignment.Top,
						TextWrapped = true,
						RichText = true,
						ZIndex = 2,
						Parent = tab.consoleLog,
					})

					tab.consoleLog.CanvasPosition = Vector2.new(0, tab.consoleLog.AbsoluteCanvasSize.Y)

					return logEntry
				end

				function tab:ClearConsole()
					for _, child in ipairs(tab.consoleLog:GetChildren()) do
						if child:IsA("TextLabel") then
							child:Destroy()
						end
					end
				end
			else
				tab.L = neowise:Create("Frame", {
					Name = "L",
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(0.5, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					ZIndex = 2,
					Parent = tab.container,
				})

				neowise:Create("UIListLayout", {
					Padding = UDim.new(0, sectionGap),
					SortOrder = Enum.SortOrder.LayoutOrder,
					Parent = tab.L,
				})

				neowise:Create("UIPadding", {
					PaddingBottom = UDim.new(0, pageInset),
					PaddingLeft = UDim.new(0, skin and 0 or pageInset),
					PaddingRight = UDim.new(0, skin and 0 or columnGutter / 2),
					PaddingTop = UDim.new(0, pageTop),
					Parent = tab.L,
				})

				tab.R = neowise:Create("Frame", {
					Name = "R",
					AnchorPoint = Vector2.new(1, 0),
					BackgroundTransparency = 1,
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.fromScale(0.5, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					ZIndex = 2,
					Parent = tab.container,
				})

				neowise:Create("UIListLayout", {
					Padding = UDim.new(0, sectionGap),
					SortOrder = Enum.SortOrder.LayoutOrder,
					Parent = tab.R,
				})

				neowise:Create("UIPadding", {
					PaddingBottom = UDim.new(0, pageInset),
					PaddingLeft = UDim.new(0, skin and 0 or columnGutter / 2),
					PaddingRight = UDim.new(0, skin and 0 or pageInset),
					PaddingTop = UDim.new(0, pageTop),
					Parent = tab.R,
				})
			end

			if not isMobile then
				tab.button.MouseEnter:Connect(function()
					tab.button.BackgroundTransparency = activeTab == tab and 0 or 0.32
				end)
				tab.button.MouseLeave:Connect(function()
					tab.button.BackgroundTransparency = activeTab == tab and 0 or 1
				end)
			end

			function tab:Show()
				if activeTab then
					activeTab.button.BackgroundTransparency = 1
					activeTab.button.TextLabel.TextColor3 = neowise.theme.text
					activeTab.button.Icon.ImageColor3 = neowise.theme.text_secondary
					activeTab.button.ActiveMark.Visible = false
					activeTab.hider.BackgroundTransparency = 0
				end
				activeTab = tab
				navigationOpen = false
				tab.button.BackgroundTransparency = 0
				tab.button.TextLabel.TextColor3 = neowise.theme.text_dim
				tab.button.Icon.ImageColor3 = neowise.theme.text_dim
				activeMark.Visible = true
				tab.hider.BackgroundTransparency = 1
				pageTitle.Text = neowise.formatCaption(name)
				self2.categories["UIPageLayout"]:JumpTo(tab.container)
				layoutWindow()
			end

			self2:BindActivation(tab.button, function()
				tab:Show()
			end)
			if firstCategory then
				firstCategory = false
				tab:Show()
			end

			local function calculateSector()
				local R = tab.counts.R
				local L = tab.counts.L

				if L > R then
					return "R"
				else
					return "L"
				end
			end

			local singleColumn
			local studioColumns = skin and tab.L and { tab.L, tab.R }

			local function placeStudioSections()
				local width = tab.container.AbsoluteSize.X
				if width < 1 or not externalLayout then
					return
				end
				local sections, heights = {}, {}
				for _, section in ipairs(tab.sections) do
					if table.find(studioColumns, section.frame.Parent) then
						sections[#sections + 1] = section
					end
				end
				table.sort(sections, function(a, b)
					return a.frame.LayoutOrder < b.frame.LayoutOrder
				end)
				local visibleCount = 0
				local hasLeft, hasRight = false, false
				for i, section in ipairs(sections) do
					heights[i] = section.frame.Visible
						and (sectionHeight + (not section.closed and section.container.Size.Y.Offset or 0))
					if heights[i] then
						visibleCount = visibleCount + 1
						hasLeft = hasLeft or section.column == "L"
						hasRight = hasRight or section.column == "R"
					end
				end
				local count, sectionWidth, gap = skin.sectionGrid(width, isMobile, visibleCount)
				local packed, used = skin.packSections(heights, count, sectionGap)
				local useTouchColumns = isMobile and count == 2 and hasLeft and hasRight
				local stride = sectionWidth + gap
				for i = #studioColumns + 1, used do
					local column = neowise:Create("Frame", {
						Name = "Column" .. i,
						BackgroundTransparency = 1,
						AutomaticSize = Enum.AutomaticSize.Y,
						ZIndex = 2,
						Parent = tab.container,
					})
					tab.L.UIListLayout:Clone().Parent = column
					tab.L.UIPadding:Clone().Parent = column
					studioColumns[i] = column
				end
				for i, column in ipairs(studioColumns) do
					column.Visible = i <= used
					if column.Visible then
						local x = math.round((i - 1) * stride)
						local right = math.round(i * stride) - gap
						column.AnchorPoint = Vector2.zero
						column.Position = UDim2.fromOffset(x, 0)
						column.Size = UDim2.fromOffset(right - x, 0)
					end
				end
				for i, section in ipairs(sections) do
					local column = useTouchColumns and (section.column == "R" and 2 or 1) or packed[i] or 1
					if section.frame.Parent ~= studioColumns[column] then
						section.frame.Parent = studioColumns[column]
					end
				end
			end

			local layoutQueued = false
			local function queueStudioSections()
				if externalLayout and not layoutQueued then
					layoutQueued = true
					task.defer(function()
						layoutQueued = false
						if tab.container.Parent then
							placeStudioSections()
						end
					end)
				end
			end

			if studioColumns then
				tab.RefreshSectionGrid = queueStudioSections
			end

			local function placeSections()
				if not tab.L then
					return
				end
				if studioColumns then
					queueStudioSections()
					return
				end
				local single = tab.container.AbsoluteSize.X < (largeText() and 740 or 560) * SCALE
				if single == singleColumn then
					return
				end
				singleColumn = single
				tab.L.Size = UDim2.fromScale(single and 1 or 0.5, 0)
				tab.L.UIPadding.PaddingRight = UDim.new(0, single and pageInset or columnGutter / 2)
				tab.R.Visible = not single
				for _, section in ipairs(tab.sections) do
					local currentParent = section.frame.Parent
					if currentParent == tab.L or currentParent == tab.R then
						section.frame.Parent = single and tab.L or tab[section.column]
					end
				end
			end
			tab.container:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeSections)
			track(GuiService:GetPropertyChangedSignal("PreferredTextSize"):Connect(placeSections))

			function tab:Sector(name, collapse, column)
				if collapse == nil then
					collapse = true
				end

				local sector = {
					closed = false,
					collapse = collapse,
					dropdowns = {},
				}
				if column ~= "L" and column ~= "R" then
					column = calculateSector()
				end
				sector.column = column
				tab.counts[column] = tab.counts[column] + 1
				table.insert(tab.sections, sector)

				sector.frame = neowise:Create("Frame", {
					Name = name,
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					Size = UDim2.new(1, 0, 0, sectionHeight),
					LayoutOrder = #tab.sections,
					ZIndex = 2,
					Parent = singleColumn and tab.L or tab[column],
				})
				if not studioColumns then
					placeSections()
				end

				sector.container = neowise:Create("Frame", {
					Name = "Container",
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(0, sectionHeight),
					Size = UDim2.fromScale(1, 0),
					ZIndex = 2,
					Parent = sector.frame,
				})
				neowise:Create("UIPadding", {
					PaddingLeft = UDim.new(0, skin and 8 * SCALE or 0),
					PaddingRight = UDim.new(0, skin and 8 * SCALE or 0),
					PaddingTop = UDim.new(0, 4 * SCALE),
					Parent = sector.container,
				})

				local containerLayout = neowise:Create("UIListLayout", {
					SortOrder = Enum.SortOrder.LayoutOrder,
					Parent = sector.container,
				})
				if studioColumns then
					sector.frame:GetPropertyChangedSignal("Visible"):Connect(queueStudioSections)
					sector.frame:GetPropertyChangedSignal("LayoutOrder"):Connect(queueStudioSections)
					sector.container:GetPropertyChangedSignal("Size"):Connect(queueStudioSections)
					queueStudioSections()
				end

				sector.title = neowise:Create("TextButton", {
					Name = "Title",
					AnchorPoint = Vector2.new(0.5, 0),
					Text = "",
					AutoButtonColor = sector.collapse,
					Selectable = sector.collapse,
					BackgroundTransparency = 1,
					Position = UDim2.fromScale(0.5, 0),
					Size = UDim2.new(1, 0, 0, sectionHeight),
					ZIndex = 2,
					Parent = sector.frame,
				})

				local function updateSectionHeight(animated)
					local contentHeight = containerLayout.AbsoluteContentSize.Y
					local groupHeight = contentHeight > 0 and contentHeight + 4 * SCALE or 0
					sector.container.Size = UDim2.new(1, 0, 0, groupHeight)
					local height = sectionHeight + (sector.closed and 0 or groupHeight)
					local size = UDim2.new(1, 0, 0, height)
					if animated then
						neowise.gs.TweenService:Create(sector.frame, tweenInfo(0.17), { Size = size }):Play()
					else
						sector.frame.Size = size
					end
				end
				containerLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
					updateSectionHeight(false)
				end)

				function sector:SetClosed(closed, animated)
					if not self.collapse or self.closed == closed then
						return
					end

					self.closed = closed
					if studioColumns then
						queueStudioSections()
					end
					if closed then
						for _, cheat in next, self.dropdowns do
							if cheat.dropped then
								cheat.fadelist()
							end
						end
					end
					local rotation = closed and 90 or 0
					if animated then
						neowise.gs.TweenService
							:Create(self.title.Arrow, tweenInfo(0.17), { Rotation = rotation })
							:Play()
					else
						self.title.Arrow.Rotation = rotation
					end
					updateSectionHeight(animated)
					if self.OnClosedChanged then
						self.OnClosedChanged(closed)
					end
				end

				self2:BindActivation(sector.title, function()
					sector:SetClosed(not sector.closed, true)
				end)

				neowise:Create("UIPadding", {
					PaddingLeft = UDim.new(0, skin and 8 * SCALE or 0),
					PaddingRight = UDim.new(0, sector.collapse and (skin and 10 or 4) * SCALE or 0),
					Parent = sector.title,
				})
				if skin then
					skin.section(sector.frame, sector.title, SCALE, sector.collapse)
				else
					neowise:Create("Frame", {
						Name = "Rule",
						Position = UDim2.new(0, 0, 1, -1),
						Size = UDim2.new(1, sector.collapse and 4 * SCALE or 0, 0, 1),
						BackgroundColor3 = neowise.theme.hairline,
						BorderSizePixel = 0,
						ZIndex = 2,
						Parent = sector.title,
					})
				end

				if sector.collapse then
					neowise:Create("ImageLabel", {
						Name = "Arrow",
						AnchorPoint = Vector2.new(1, 0.5),
						BackgroundTransparency = 1,
						Position = UDim2.fromScale(1, 0.5),
						Size = UDim2.fromOffset(10 * SCALE, 5 * SCALE),
						Image = neowise.icons.arrow_white,
						ImageColor3 = neowise.theme.text_secondary,
						ZIndex = 2,
						Parent = sector.title,
					})
				end

				neowise:Create("TextLabel", {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, sector.collapse and -20 * SCALE or 0, 1, 0),
					FontFace = neowise.fonts.Inter_SemiBold,
					Text = neowise.formatCaption(name),
					TextColor3 = neowise.theme.text_dim,
					TextSize = (isMobile and 17 or (desktopSkin and skin.desktop.headingText or 16)) * SCALE,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = 2,
					Parent = sector.title,
				})

				local rows = 0
				local function fitLabel(label, row, reserve)
					if desktopSkin and reserve > 0 then
						label.Size = UDim2.new(1, -reserve, 1, -4)
						label.TextWrapped = true
						return
					end
					label.Size = UDim2.new(1, -reserve, 0, 0)
					label.AutomaticSize = Enum.AutomaticSize.Y
					label.TextWrapped = true
					local function resize()
						row.Size = UDim2.new(1, 0, 0, math.max(rowHeight, label.TextBounds.Y + 8 * SCALE))
					end
					label:GetPropertyChangedSignal("TextBounds"):Connect(resize)
					resize()
				end

				local function bindDropdown(cheat, listLayout, rowLayout, buildOptions)
					local empty = neowise:Create("TextLabel", {
						Size = UDim2.new(1, 0, 0, optionHeight),
						BackgroundTransparency = 1,
						FontFace = neowise.fonts.Inter_Regular,
						Text = "No options",
						TextColor3 = neowise.theme.text_secondary,
						TextSize = 12 * SCALE,
						ZIndex = 3,
						Parent = cheat.list,
					})
					cheat.list.ChildAdded:Connect(function(child)
						if child:IsA("TextButton") then
							empty.Visible = false
						end
					end)
					cheat.list.ChildRemoved:Connect(function(child)
						if child:IsA("TextButton") then
							empty.Visible = cheat.list:FindFirstChildWhichIsA("TextButton") == nil
						end
					end)

					local function layoutList()
						local height = cheat.dropped and math.min(listLayout.AbsoluteContentSize.Y, optionListLimit)
							or 0
						cheat.listContainer.Size = UDim2.new(1, 0, 0, height)
						cheat.list.Size = UDim2.fromOffset(optionListWidth, height)
					end
					cheat.listContainer.Visible = false
					cheat.list.BackgroundTransparency = 0
					listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(layoutList)
					rowLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
						cheat.frame.Size = UDim2.new(1, 0, 0, rowLayout.AbsoluteContentSize.Y)
					end)

					function cheat.fadelist()
						cheat.dropped = not cheat.dropped
						if cheat.dropped then
							for _, other in ipairs(sector.dropdowns) do
								if other ~= cheat and other.dropped then
									other.fadelist()
								end
							end
							if not cheat.optionsBuilt then
								cheat.optionsBuilt = true
								buildOptions()
							end
						elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(cheat.list) then
							GuiService.SelectedObject = cheat.dropdown
						end
						for _, child in ipairs(cheat.list:GetChildren()) do
							if child:IsA("TextButton") then
								child.Selectable = cheat.dropped
							end
						end
						cheat.arrow.Rotation = cheat.dropped and 180 or 0
						cheat.listContainer.Visible = cheat.dropped
						layoutList()
					end
					self2:BindActivation(cheat.dropdown, cheat.fadelist)
				end

				function sector:Cheat(kind, name, callback, data)
					if not data then
						data = {}
					end

					local cheat = {}
					cheat.value = nil
					cheat.kind = kind

					cheat.frame = neowise:Create("Frame", {
						Name = name,
						BackgroundTransparency = 1,
						Size = UDim2.new(1, 0, 0, rowHeight),
						LayoutOrder = rows,
						ZIndex = 2,
						Parent = sector.container,
					})
					rows = rows + 1

					cheat.title = neowise:Create("TextLabel", {
						Name = "Title",
						AnchorPoint = Vector2.new(0, 0.5),
						BackgroundTransparency = 1,
						Position = UDim2.fromScale(0, 0.5),
						Size = UDim2.fromScale(0.5, 1),
						FontFace = neowise.fonts.Inter_Regular,
						Text = neowise.formatCaption(name),
						TextColor3 = neowise.theme.text_title,
						TextSize = controlText,
						TextXAlignment = Enum.TextXAlignment.Left,
						ZIndex = 2,
						Parent = cheat.frame,
					})

					if kind then
						if string.lower(kind) == "label" then
							cheat.title.TextColor3 = neowise.theme.text_secondary
							fitLabel(cheat.title, cheat.frame, 0)

							function cheat:SetValue(value)
								cheat.value = tostring(value)
								cheat.title.Text = tostring(value)
							end
						elseif string.lower(kind) == "textbox" then
							local textboxWidth = 110 * SCALE
							fitLabel(cheat.title, cheat.frame, textboxWidth + 10 * SCALE)

							cheat.textbox = neowise:Create("TextBox", {
								Name = "TextBox",
								AnchorPoint = Vector2.new(1, 0.5),
								BackgroundColor3 = neowise.theme.button_background,
								Position = UDim2.fromScale(1, 0.5),
								Size = UDim2.fromOffset(textboxWidth, isMobile and rowHeight or rowHeight - 2 * SCALE),
								FontFace = neowise.fonts.Inter_Regular,
								Text = "",
								ClearTextOnFocus = false,
								Selectable = true,
								PlaceholderText = neowise.formatCaption(data.placeholder or "Enter a value"),
								PlaceholderColor3 = neowise.theme.text_secondary,
								TextColor3 = neowise.theme.text_title,
								TextSize = controlText,
								TextTruncate = Enum.TextTruncate.AtEnd,
								ZIndex = 2,
								Parent = cheat.frame,
							})

							neowise:Create("UICorner", {
								CornerRadius = UDim.new(0, 6 * SCALE),
								Parent = cheat.textbox,
							})

							local focusBorder = neowise:Create("UIStroke", {
								Color = neowise.theme.text_dim,
								ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
								Enabled = false,
								Parent = cheat.textbox,
							})
							local function commit(value)
								cheat.value = textValue(value)
								cheat.textbox.Text = cheat.value
								if callback then
									local ok, err = pcall(callback, cheat.value)
									if not ok then
										warn("error: " .. tostring(err))
									end
								end
							end
							cheat.textbox.Focused:Connect(function()
								focusBorder.Enabled = true
								cheat.textbox.TextTruncate = Enum.TextTruncate.None
								onKeyboardChange()
							end)
							cheat.textbox.FocusLost:Connect(function()
								focusBorder.Enabled = false
								cheat.textbox.TextTruncate = Enum.TextTruncate.AtEnd
								if cheat.textbox.Text ~= cheat.value then
									commit(cheat.textbox.Text)
								end
							end)

							function cheat:SetValue(value)
								commit(value)
							end
						elseif string.lower(kind) == "toggle" then
							cheat.value = data.enabled == true
							cheat.toggle = neowise:Create("TextButton", {
								Name = "Toggle",
								AnchorPoint = Vector2.new(1, 0.5),
								AutoButtonColor = false,
								BackgroundTransparency = 1,
								Position = UDim2.fromScale(1, 0.5),
								Size = UDim2.new(1, 0, 1, 0),
								Text = "",
								ZIndex = 3,
								Parent = cheat.frame,
							})
							local switchWidth = (isMobile and 42 or 32) * SCALE
							fitLabel(cheat.title, cheat.frame, switchWidth + 10 * SCALE)
							local switchHeight = (isMobile and 25 or 18) * SCALE
							local thumbSize = switchHeight - 4 * SCALE
							local indicator = neowise:Create("Frame", {
								Name = "Indicator",
								AnchorPoint = Vector2.new(1, 0.5),
								Position = UDim2.fromScale(1, 0.5),
								Size = UDim2.fromOffset(switchWidth, switchHeight),
								BackgroundColor3 = neowise.theme.switch_off,
								BorderSizePixel = 0,
								ZIndex = 3,
								Parent = cheat.toggle,
							})
							neowise:Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = indicator })
							local thumb = neowise:Create("Frame", {
								Name = "Thumb",
								AnchorPoint = Vector2.new(0, 0.5),
								Position = UDim2.new(0, 2 * SCALE, 0.5, 0),
								Size = UDim2.fromOffset(thumbSize, thumbSize),
								BackgroundColor3 = neowise.theme.switch_knob_off,
								BorderSizePixel = 0,
								ZIndex = 4,
								Parent = indicator,
							})
							neowise:Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = thumb })
							local function draw(animated)
								local knobColor = cheat.value and neowise.theme.background
									or neowise.theme.switch_knob_off
								local left = cheat.value and switchWidth - thumbSize - 2 * SCALE or 2 * SCALE
								local position = UDim2.new(0, left, 0.5, 0)
								indicator.BackgroundColor3 = cheat.value and neowise.theme.text_dim
									or neowise.theme.switch_off
								if animated then
									neowise.gs.TweenService
										:Create(thumb, tweenInfo(0.14), {
											Position = position,
											BackgroundColor3 = knobColor,
										})
										:Play()
								else
									thumb.Position = position
									thumb.BackgroundColor3 = knobColor
								end
							end
							local function setToggle(value, animated)
								cheat.value = value
								draw(animated)
								if callback then
									local ok, err = pcall(callback, value)
									if not ok then
										warn("error: " .. tostring(err))
									end
								end
							end
							function cheat:SetValue(value)
								setToggle(value, false)
							end
							self2:BindActivation(cheat.toggle, function()
								setToggle(not cheat.value, true)
							end)
							if not isMobile then
								cheat.toggle.MouseEnter:Connect(function()
									indicator.BackgroundTransparency = 0.13
								end)
								cheat.toggle.MouseLeave:Connect(function()
									indicator.BackgroundTransparency = 0
								end)
							end
							draw(false)
						elseif string.lower(kind) == "dropdown" then
							if data then
								if data.default then
									cheat.value = data.default
								elseif data.options then
									cheat.value = data.options[1]
								else
									cheat.value = "None"
								end
							end

							local options = data.options or {}

							cheat.dropped = false

							local dropdownLayout = neowise:Create("UIListLayout", {
								Padding = UDim.new(0, 2 * SCALE),
								SortOrder = Enum.SortOrder.LayoutOrder,
								Parent = cheat.frame,
							})

							local dropdownButtonContainer = neowise:Create("Frame", {
								Name = "DropdownButtonContainer",
								BackgroundTransparency = 1,
								Size = UDim2.new(1, 0, 0, rowHeight),
								ZIndex = 2,
								LayoutOrder = 1,
								Parent = cheat.frame,
							})

							cheat.title.Parent = dropdownButtonContainer
							fitLabel(cheat.title, dropdownButtonContainer, dropdownWidth + 12 * SCALE)

							cheat.dropdown = neowise:Create("TextButton", {
								Name = "Dropdown",
								AnchorPoint = Vector2.new(1, 0.5),
								AutoButtonColor = false,
								BackgroundColor3 = neowise.theme.button_background,
								Position = UDim2.fromScale(1, 0.5),
								Size = UDim2.fromOffset(dropdownWidth, isMobile and rowHeight or rowHeight - 4 * SCALE),
								Text = "",
								ZIndex = 2,
								Parent = dropdownButtonContainer,
							})

							neowise:Create("UICorner", {
								CornerRadius = UDim.new(0, 10 * SCALE),
								Parent = cheat.dropdown,
							})

							neowise:Create("UIPadding", {
								PaddingRight = UDim.new(0, 8 * SCALE),
								Parent = cheat.dropdown,
							})

							cheat.arrow = neowise:Create("ImageLabel", {
								Name = "Arrow",
								AnchorPoint = Vector2.new(1, 0.5),
								BackgroundTransparency = 1,
								Position = UDim2.fromScale(1, 0.5),
								Size = UDim2.fromOffset(10 * SCALE, 5 * SCALE),
								Image = neowise.icons.arrow_white,
								ImageColor3 = neowise.theme.text_secondary,
								ZIndex = 2,
								Parent = cheat.dropdown,
							})

							cheat.selected = neowise:Create("TextLabel", {
								Name = "Selected",
								AnchorPoint = Vector2.new(0, 0.5),
								BackgroundTransparency = 1,
								Position = UDim2.new(0, 8 * SCALE, 0.5, 0),
								Size = UDim2.new(1, -27 * SCALE, 1, 0),
								FontFace = neowise.fonts.Inter_Regular,
								Text = tostring(cheat.value),
								TextColor3 = neowise.theme.text_title,
								TextSize = (isMobile and 14 or 12) * SCALE,
								TextXAlignment = Enum.TextXAlignment.Left,
								TextTruncate = Enum.TextTruncate.AtEnd,
								ZIndex = 2,
								Parent = cheat.dropdown,
							})

							cheat.listContainer = neowise:Create("Frame", {
								Name = "ListContainer",
								BackgroundTransparency = 1,
								Size = UDim2.fromScale(1, 0),
								ZIndex = 2,
								LayoutOrder = 2,
								Parent = cheat.frame,
							})

							cheat.list = neowise:Create("ScrollingFrame", {
								Name = "List",
								AnchorPoint = Vector2.new(1, 0),
								BackgroundColor3 = neowise.theme.button_background,
								BackgroundTransparency = 1,
								BorderSizePixel = 0,
								Position = UDim2.fromScale(1, 0),
								Size = UDim2.fromOffset(optionListWidth, 0),
								CanvasSize = UDim2.fromScale(0, 0),
								ZIndex = 3,
								AutomaticCanvasSize = Enum.AutomaticSize.Y,
								ScrollingDirection = Enum.ScrollingDirection.Y,
								ScrollBarThickness = 0,
								Parent = cheat.listContainer,
							})

							neowise:Create("UIPadding", {
								PaddingLeft = UDim.new(0, 8 * SCALE),
								PaddingRight = UDim.new(0, 8 * SCALE),
								Parent = cheat.list,
							})

							local listLayout = neowise:Create("UIListLayout", {
								SortOrder = Enum.SortOrder.LayoutOrder,
								Parent = cheat.list,
							})

							neowise:Create("UICorner", {
								CornerRadius = UDim.new(0, 10 * SCALE),
								Parent = cheat.list,
							})

							local function refreshOptions()
								for _, child in next, cheat.list:GetChildren() do
									if child:IsA("TextButton") then
										child:Destroy()
									end
								end

								local icons = fieldsIcons:FindFirstChild("SmallFieldIcons")
								for index, value in ipairs(options) do
									local button

									local decal = icons and icons:FindFirstChild(tostring(value))
									local fieldIcon = decal and decal:IsA("Decal") and decal.Texture

									if fieldIcon then
										button = neowise:Create("TextButton", {
											BackgroundColor3 = Color3.new(1, 1, 1),
											BackgroundTransparency = 1,
											Size = UDim2.new(1, 0, 0, optionHeight),
											LayoutOrder = index,
											Text = "",
											ZIndex = 3,
										})

										neowise:Create("TextLabel", {
											BackgroundTransparency = 1,
											AnchorPoint = Vector2.new(1, 0.5),
											Position = UDim2.fromScale(1, 0.5),
											Size = UDim2.fromScale(0.85, 1),
											FontFace = neowise.fonts.Inter_Regular,
											Text = value,
											TextColor3 = neowise.theme.text_title,
											TextXAlignment = Enum.TextXAlignment.Left,
											TextSize = 12 * SCALE,
											TextTruncate = Enum.TextTruncate.AtEnd,
											ZIndex = 3,
											Parent = button,
										})

										neowise:Create("ImageLabel", {
											Name = "FieldIcon",
											AnchorPoint = Vector2.new(0, 0.5),
											BackgroundTransparency = 1,
											Rotation = 0,
											Position = UDim2.fromScale(0, 0.5),
											Size = UDim2.fromOffset(15 * SCALE, 15 * SCALE),
											Image = fieldIcon,
											ZIndex = 3,
											Parent = button,
										})

										if not isMobile then
											button.MouseEnter:Connect(function()
												neowise.gs["TweenService"]
													:Create(
														button.TextLabel,
														TweenInfo.new(0.1),
														{ TextColor3 = Color3.fromRGB(255, 255, 255) }
													)
													:Play()
											end)
											button.MouseLeave:Connect(function()
												neowise.gs["TweenService"]
													:Create(
														button.TextLabel,
														TweenInfo.new(0.1),
														{ TextColor3 = neowise.theme.text_title }
													)
													:Play()
											end)
										end
									else
										button = neowise:Create("TextButton", {
											BackgroundColor3 = Color3.new(1, 1, 1),
											BackgroundTransparency = 1,
											Size = UDim2.new(1, 0, 0, optionHeight),
											LayoutOrder = index,
											ZIndex = 3,
											FontFace = neowise.fonts.Inter_Regular,
											Text = value,
											TextColor3 = neowise.theme.text_title,
											TextXAlignment = Enum.TextXAlignment.Left,
											TextSize = 12 * SCALE,
											TextTruncate = Enum.TextTruncate.AtEnd,
										})

										if not isMobile then
											button.MouseEnter:Connect(function()
												neowise.gs["TweenService"]
													:Create(
														button,
														TweenInfo.new(0.1),
														{ TextColor3 = Color3.fromRGB(255, 255, 255) }
													)
													:Play()
											end)
											button.MouseLeave:Connect(function()
												neowise.gs["TweenService"]
													:Create(
														button,
														TweenInfo.new(0.1),
														{ TextColor3 = neowise.theme.text_title }
													)
													:Play()
											end)
										end
									end

									button.Parent = cheat.list

									local function selectOption()
										if cheat.dropped then
											cheat.value = value
											cheat.selected.Text = value

											cheat.fadelist()

											if callback then
												local s, e = pcall(function()
													callback(cheat.value)
												end)

												if not s then
													warn("error: " .. e)
												end
											end
										end
									end

									self2:BindActivation(button, selectOption)

									button.Selectable = cheat.dropped
								end
							end

							bindDropdown(cheat, listLayout, dropdownLayout, refreshOptions)

							if not isMobile then
								cheat.dropdown.MouseEnter:Connect(function()
									neowise.gs["TweenService"]
										:Create(
											cheat.selected,
											TweenInfo.new(0.1),
											{ TextColor3 = Color3.fromRGB(255, 255, 255) }
										)
										:Play()
								end)
								cheat.dropdown.MouseLeave:Connect(function()
									neowise.gs["TweenService"]
										:Create(
											cheat.selected,
											TweenInfo.new(0.1),
											{ TextColor3 = neowise.theme.text_title }
										)
										:Play()
								end)
							end

							function cheat:Clear()
								if cheat.optionsBuilt then
									refreshOptions()
								end
							end

							function cheat:RemoveOption(value)
								local removed = false
								for index, option in next, options do
									if option == value then
										table.remove(options, index)
										removed = true
										break
									end
								end

								if removed and cheat.optionsBuilt then
									refreshOptions()
								end

								return removed
							end

							function cheat:AddOption(value)
								table.insert(options, value)
								if cheat.optionsBuilt then
									refreshOptions()
								end
							end

							function cheat:SetValue(value)
								cheat.selected.Text = value
								cheat.value = value

								if cheat.dropped then
									cheat.fadelist()
								end

								if callback then
									local s, e = pcall(function()
										callback(cheat.value)
									end)

									if not s then
										warn("error: " .. e)
									end
								end
							end

							table.insert(sector.dropdowns, cheat)
						elseif string.lower(kind) == "multidropdown" then
							cheat.value = {}
							cheat.buttons = {}

							local options = data.options or {}

							cheat.dropped = false

							local dropdownLayout = neowise:Create("UIListLayout", {
								Padding = UDim.new(0, 2 * SCALE),
								SortOrder = Enum.SortOrder.LayoutOrder,
								Parent = cheat.frame,
							})

							local dropdownButtonContainer = neowise:Create("Frame", {
								Name = "DropdownButtonContainer",
								BackgroundTransparency = 1,
								Size = UDim2.new(1, 0, 0, rowHeight),
								ZIndex = 2,
								LayoutOrder = 1,
								Parent = cheat.frame,
							})

							cheat.title.Parent = dropdownButtonContainer
							fitLabel(cheat.title, dropdownButtonContainer, dropdownWidth + 12 * SCALE)

							cheat.dropdown = neowise:Create("TextButton", {
								Name = "MultiDropdown",
								AnchorPoint = Vector2.new(1, 0.5),
								AutoButtonColor = false,
								BackgroundColor3 = neowise.theme.button_background,
								Position = UDim2.fromScale(1, 0.5),
								Size = UDim2.fromOffset(dropdownWidth, isMobile and rowHeight or rowHeight - 4 * SCALE),
								Text = "",
								ZIndex = 2,
								Parent = dropdownButtonContainer,
							})

							neowise:Create("UICorner", {
								CornerRadius = UDim.new(0, 10 * SCALE),
								Parent = cheat.dropdown,
							})

							neowise:Create("UIPadding", {
								PaddingRight = UDim.new(0, 8 * SCALE),
								Parent = cheat.dropdown,
							})

							cheat.arrow = neowise:Create("ImageLabel", {
								Name = "Arrow",
								AnchorPoint = Vector2.new(1, 0.5),
								BackgroundTransparency = 1,
								Position = UDim2.fromScale(1, 0.5),
								Size = UDim2.fromOffset(10 * SCALE, 5 * SCALE),
								Image = neowise.icons.arrow_white,
								ImageColor3 = neowise.theme.text_secondary,
								ZIndex = 2,
								Parent = cheat.dropdown,
							})

							cheat.selected = neowise:Create("TextLabel", {
								Name = "Selected",
								AnchorPoint = Vector2.new(0, 0.5),
								BackgroundTransparency = 1,
								Position = UDim2.new(0, 8 * SCALE, 0.5, 0),
								Size = UDim2.new(1, -27 * SCALE, 1, 0),
								FontFace = neowise.fonts.Inter_Regular,
								Text = "None",
								TextColor3 = neowise.theme.text_title,
								TextSize = (isMobile and 14 or 12) * SCALE,
								TextXAlignment = Enum.TextXAlignment.Left,
								TextTruncate = Enum.TextTruncate.AtEnd,
								ZIndex = 2,
								Parent = cheat.dropdown,
							})

							cheat.listContainer = neowise:Create("Frame", {
								Name = "ListContainer",
								BackgroundTransparency = 1,
								Size = UDim2.fromScale(1, 0),
								ZIndex = 2,
								LayoutOrder = 2,
								Parent = cheat.frame,
							})

							cheat.list = neowise:Create("ScrollingFrame", {
								Name = "List",
								AnchorPoint = Vector2.new(1, 0),
								BackgroundColor3 = neowise.theme.button_background,
								BackgroundTransparency = 1,
								BorderSizePixel = 0,
								Position = UDim2.fromScale(1, 0),
								Size = UDim2.fromOffset(optionListWidth, 0),
								CanvasSize = UDim2.fromScale(0, 0),
								ZIndex = 3,
								AutomaticCanvasSize = Enum.AutomaticSize.Y,
								ScrollingDirection = Enum.ScrollingDirection.Y,
								ScrollBarThickness = 0,
								Parent = cheat.listContainer,
							})

							neowise:Create("UIPadding", {
								PaddingLeft = UDim.new(0, 8 * SCALE),
								PaddingRight = UDim.new(0, 8 * SCALE),
								Parent = cheat.list,
							})

							local listLayout = neowise:Create("UIListLayout", {
								SortOrder = Enum.SortOrder.LayoutOrder,
								Parent = cheat.list,
							})

							neowise:Create("UICorner", {
								CornerRadius = UDim.new(0, 10 * SCALE),
								Parent = cheat.list,
							})

							local function updateSelectedText()
								if #cheat.value > 0 then
									cheat.selected.Text = #cheat.value .. " selected"
								else
									cheat.selected.Text = "None"
								end
							end

							local function drawOption(button, selected)
								button.SelectionMark.Visible = selected
								button.TextColor3 = selected and neowise.theme.text_dim or neowise.theme.text_title
							end

							local function refreshOptions()
								for _, child in next, cheat.list:GetChildren() do
									if child:IsA("TextButton") then
										child:Destroy()
									end
								end

								cheat.buttons = {}

								for index, value in ipairs(options) do
									local button = neowise:Create("TextButton", {
										BackgroundColor3 = Color3.new(1, 1, 1),
										BackgroundTransparency = 1,
										Size = UDim2.new(1, 0, 0, optionHeight),
										LayoutOrder = index,
										ZIndex = 3,
										FontFace = neowise.fonts.Inter_Regular,
										Text = value,
										TextColor3 = neowise.theme.text_title,
										TextXAlignment = Enum.TextXAlignment.Left,
										TextSize = 12 * SCALE,
										TextTruncate = Enum.TextTruncate.AtEnd,
									})

									table.insert(cheat.buttons, button)
									button.Parent = cheat.list
									button.Name = value
									local mark = neowise:Create("Frame", {
										Name = "SelectionMark",
										AnchorPoint = Vector2.new(1, 0.5),
										Position = UDim2.fromScale(1, 0.5),
										Size = UDim2.fromOffset(9 * SCALE, 9 * SCALE),
										BackgroundTransparency = 1,
										ZIndex = 4,
										Parent = button,
									})
									for index = 1, 2 do
										neowise:Create("Frame", {
											AnchorPoint = Vector2.new(0.5, 0.5),
											Position = UDim2.fromScale(
												index == 1 and 0.27 or 0.62,
												index == 1 and 0.64 or 0.42
											),
											Size = UDim2.fromOffset((index == 1 and 4 or 8) * SCALE, 1.5 * SCALE),
											BackgroundColor3 = neowise.theme.text_dim,
											BorderSizePixel = 0,
											Rotation = index == 1 and 45 or -45,
											ZIndex = 4,
											Parent = mark,
										})
									end
									neowise:Create(
										"UIPadding",
										{ PaddingRight = UDim.new(0, 15 * SCALE), Parent = button }
									)
									mark.Position = UDim2.new(1, 15 * SCALE, 0.5, 0)
									drawOption(button, table.find(cheat.value, value) ~= nil)

									if not isMobile then
										button.MouseEnter:Connect(function()
											if not table.find(cheat.value, value) then
												neowise.gs["TweenService"]
													:Create(
														button,
														TweenInfo.new(0.1),
														{ TextColor3 = Color3.fromRGB(255, 255, 255) }
													)
													:Play()
											end
										end)
										button.MouseLeave:Connect(function()
											if not table.find(cheat.value, value) then
												neowise.gs["TweenService"]
													:Create(
														button,
														TweenInfo.new(0.1),
														{ TextColor3 = neowise.theme.text_title }
													)
													:Play()
											end
										end)
									end

									local function toggleMultiValue()
										if cheat.dropped then
											local selected = table.find(cheat.value, value)
											if selected then
												table.remove(cheat.value, selected)
											else
												table.insert(cheat.value, value)
											end

											drawOption(button, selected == nil)
											updateSelectedText()

											if callback then
												local s, e = pcall(function()
													callback(cheat.value)
												end)

												if not s then
													warn("error: " .. e)
												end
											end
										end
									end

									self2:BindActivation(button, toggleMultiValue)
									button.Selectable = cheat.dropped
								end
							end
							bindDropdown(cheat, listLayout, dropdownLayout, refreshOptions)

							if not isMobile then
								cheat.dropdown.MouseEnter:Connect(function()
									neowise.gs["TweenService"]
										:Create(
											cheat.selected,
											TweenInfo.new(0.1),
											{ TextColor3 = Color3.fromRGB(255, 255, 255) }
										)
										:Play()
								end)
								cheat.dropdown.MouseLeave:Connect(function()
									neowise.gs["TweenService"]
										:Create(
											cheat.selected,
											TweenInfo.new(0.1),
											{ TextColor3 = neowise.theme.text_title }
										)
										:Play()
								end)
							end

							function cheat:Clear()
								cheat.value = {}
								updateSelectedText()
								if cheat.optionsBuilt then
									refreshOptions()
								end
							end

							function cheat:RemoveOption(value)
								local removed = false
								for index, option in next, options do
									if option == value then
										table.remove(options, index)
										removed = true
										break
									end
								end

								if table.find(cheat.value, value) then
									table.remove(cheat.value, table.find(cheat.value, value))
									updateSelectedText()
								end

								if removed and cheat.optionsBuilt then
									refreshOptions()
								end

								return removed
							end

							function cheat:AddOption(value)
								table.insert(options, value)
								if cheat.optionsBuilt then
									refreshOptions()
								end
							end

							function cheat:SetValue(value)
								cheat.value = value
								updateSelectedText()

								for _, v in ipairs(cheat.buttons) do
									drawOption(v, table.find(cheat.value, v.Text) ~= nil)
								end

								if callback then
									local s, e = pcall(function()
										callback(cheat.value)
									end)

									if not s then
										warn("error: " .. e)
									end
								end
							end

							table.insert(sector.dropdowns, cheat)
						elseif string.lower(kind) == "slider" then
							cheat.value = 0

							local suffix = data.suffix or "%"
							local minimum = data.min or 0
							local maximum = data.max or 1
							local default = data.default or minimum
							local precise = data.precise

							cheat.title:Destroy()

							cheat.slider = neowise:Create("Frame", {
								Name = "Slider",
								BackgroundTransparency = 1,
								Size = UDim2.new(1, 0, 0, isMobile and rowHeight or rowHeight - 2 * SCALE),
								Position = UDim2.fromScale(0, 0.5),
								AnchorPoint = Vector2.new(0, 0.5),
								ZIndex = 2,
								Parent = cheat.frame,
							})

							local trackBar = neowise:Create("Frame", {
								Name = "Track",
								AnchorPoint = Vector2.new(0, 1),
								Position = UDim2.new(0, 4 * SCALE, 1, -4 * SCALE),
								Size = UDim2.new(1, -8 * SCALE, 0, 3 * SCALE),
								BackgroundColor3 = neowise.theme.separator,
								BorderSizePixel = 0,
								ZIndex = 2,
								Parent = cheat.slider,
							})
							neowise:Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = trackBar })

							cheat.sliderbar = neowise:Create("Frame", {
								Name = "Sliderbar",
								AnchorPoint = Vector2.new(0, 0.5),
								BackgroundColor3 = neowise.theme.text_title,
								BorderSizePixel = 0,
								Position = UDim2.fromScale(0, 0.5),
								Size = UDim2.fromScale(0, 1),
								ZIndex = 2,
								Parent = trackBar,
							})
							neowise:Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = cheat.sliderbar })
							local thumb = neowise:Create("Frame", {
								Name = "Thumb",
								AnchorPoint = Vector2.new(0.5, 0.5),
								Position = UDim2.fromScale(0, 0.5),
								Size = UDim2.fromOffset(8 * SCALE, 8 * SCALE),
								BackgroundColor3 = neowise.theme.text_dim,
								BorderSizePixel = 0,
								ZIndex = 3,
								Parent = trackBar,
							})
							neowise:Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = thumb })

							cheat.nameLabel = neowise:Create("TextLabel", {
								Name = "NameLabel",
								AnchorPoint = Vector2.new(0, 0.5),
								BackgroundTransparency = 1,
								Position = UDim2.new(0, 0, 0.5, -4 * SCALE),
								Size = UDim2.new(1, -66 * SCALE, 1, 0),
								ZIndex = 3,
								FontFace = neowise.fonts.Inter_Medium,
								Text = neowise.formatCaption(name),
								TextColor3 = neowise.theme.text_title,
								TextSize = 12 * SCALE,
								TextXAlignment = Enum.TextXAlignment.Left,
								TextTruncate = Enum.TextTruncate.AtEnd,
								Parent = cheat.slider,
							})

							cheat.numbervalue = neowise:Create("TextLabel", {
								Name = "Value",
								AnchorPoint = Vector2.new(1, 0.5),
								BackgroundTransparency = 1,
								Position = UDim2.new(1, 0, 0.5, -4 * SCALE),
								Size = UDim2.fromOffset(52 * SCALE, rowHeight - 2 * SCALE),
								ZIndex = 3,
								FontFace = neowise.fonts.Inter_SemiBold,
								Text = tostring(cheat.value) .. suffix,
								TextColor3 = neowise.theme.text_dim,
								TextSize = 12 * SCALE,
								TextXAlignment = Enum.TextXAlignment.Right,
								Parent = cheat.slider,
							})

							local clickArea = neowise:Create("TextButton", {
								Name = "ClickArea",
								BackgroundTransparency = 1,
								Size = UDim2.fromScale(1, 1),
								Text = "",
								Selectable = true,
								ZIndex = 4,
								Parent = cheat.slider,
							})

							local function setSliderValue(value)
								value = math.clamp(value, minimum, maximum)

								local percent = maximum > minimum and (value - minimum) / (maximum - minimum) or 0
								cheat.value = value

								if precise then
									cheat.numbervalue.Text = tostring(math.floor(value)) .. suffix
								else
									cheat.numbervalue.Text = string.format("%.2f", value) .. suffix
								end

								cheat.sliderbar.Size = UDim2.fromScale(percent, 1)
								thumb.Position = UDim2.fromScale(percent, 0.5)
							end

							local function getValueFromPosition(posX)
								local sliderWidth = math.max(1, trackBar.AbsoluteSize.X)
								local sliderStart = trackBar.AbsolutePosition.X

								local percent = math.clamp((posX - sliderStart) / sliderWidth, 0, 1)
								return minimum + (maximum - minimum) * percent
							end

							function cheat:SetValue(value)
								setSliderValue(value)
								if callback then
									local ok, err = pcall(callback, precise and math.floor(cheat.value) or cheat.value)
									if not ok then
										warn("error: " .. tostring(err))
									end
								end
							end
							cheat:SetValue(default)
							sliderKeys[clickArea] = function(direction)
								local step = precise and 1 or math.max((maximum - minimum) / 100, 0.01)
								cheat:SetValue(cheat.value + step * direction)
							end

							local activeGesture
							local function stopDrag()
								if activeGesture then
									for _, connection in ipairs(activeGesture) do
										connection:Disconnect()
									end
									activeGesture = nil
								end
							end
							clickArea.Destroying:Connect(function()
								stopDrag()
								sliderKeys[clickArea] = nil
							end)
							clickArea.InputBegan:Connect(function(input)
								local touch = input.UserInputType == Enum.UserInputType.Touch
								if
									activeGesture
									or (not touch and input.UserInputType ~= Enum.UserInputType.MouseButton1)
								then
									return
								end
								local start = input.Position
								local dragging = not touch
								activeGesture = {}
								if dragging then
									cheat:SetValue(getValueFromPosition(start.X))
								end
								table.insert(
									activeGesture,
									UserInputService.InputChanged:Connect(function(change)
										if touch then
											if change ~= input then
												return
											end
											local delta = change.Position - start
											if
												not dragging
												and math.abs(delta.Y) >= 6
												and math.abs(delta.Y) > math.abs(delta.X)
											then
												stopDrag()
												return
											end
											dragging = dragging or math.abs(delta.X) >= 6
										elseif change.UserInputType ~= Enum.UserInputType.MouseMovement then
											return
										end
										if dragging then
											cheat:SetValue(getValueFromPosition(change.Position.X))
										end
									end)
								)
								table.insert(
									activeGesture,
									UserInputService.InputEnded:Connect(function(ended)
										if
											ended == input
											or (not touch and ended.UserInputType == Enum.UserInputType.MouseButton1)
										then
											if
												touch
												and not dragging
												and ended.UserInputState ~= Enum.UserInputState.Cancel
											then
												cheat:SetValue(getValueFromPosition(ended.Position.X))
											end
											stopDrag()
										end
									end)
								)
								table.insert(activeGesture, UserInputService.WindowFocusReleased:Connect(stopDrag))
							end)
						elseif string.lower(kind) == "button" then
							local button_text = data and data.text
							local buttonWidth = 100 * SCALE
							fitLabel(cheat.title, cheat.frame, buttonWidth + 10 * SCALE)

							cheat.button = neowise:Create("TextButton", {
								Name = "Button",
								AnchorPoint = Vector2.new(1, 0.5),
								BackgroundColor3 = neowise.theme.button_background,
								Position = UDim2.fromScale(1, 0.5),
								Size = UDim2.fromOffset(buttonWidth, isMobile and rowHeight or rowHeight - 2 * SCALE),
								FontFace = neowise.fonts.Inter_Regular,
								Text = neowise.formatCaption(button_text or "Button"),
								TextColor3 = neowise.theme.text_title,
								TextSize = 12 * SCALE,
								ZIndex = 2,
								Parent = cheat.frame,
							})

							neowise:Create("UICorner", {
								CornerRadius = UDim.new(0, 10 * SCALE),
								Parent = cheat.button,
							})

							local function handleButtonClick()
								if callback then
									local s, e = pcall(function()
										callback()
									end)

									if not s then
										warn("error: " .. e)
									end
								end
							end

							self2:BindActivation(cheat.button, handleButtonClick)

							function cheat:Fire()
								handleButtonClick()
							end
						elseif string.lower(kind) == "monstercard" then
							local thumbSize = (data.imageHeight or 96) * SCALE
							local cardPaddingX = 8 * SCALE
							local cardPaddingY = 10 * SCALE
							local thumbGap = 8 * SCALE
							local nameHeight = 14 * SCALE
							local timerHeight = 12 * SCALE
							local textGap = 4 * SCALE
							local rowHeight = data.rowHeight and (data.rowHeight * SCALE)
								or (thumbSize + thumbGap + nameHeight + textGap + timerHeight + cardPaddingY * 2)

							local ALIVE_COLOR = Color3.fromRGB(120, 220, 140)
							local COUNTDOWN_COLOR = neowise.theme.text_dim

							cheat.title:Destroy()
							cheat.frame.Size = UDim2.new(1, 0, 0, rowHeight + 16)

							cheat.card = neowise:Create("Frame", {
								Name = "Card",
								BackgroundColor3 = neowise.theme.button_background,
								Size = UDim2.new(1, 0, 0, rowHeight),
								ZIndex = 2,
								Parent = cheat.frame,
							})

							neowise:Create("UICorner", {
								CornerRadius = UDim.new(0, 10 * SCALE),
								Parent = cheat.card,
							})

							local cardStroke = neowise:Create("UIStroke", {
								Name = "CardStroke",
								Color = neowise.theme.separator,
								Thickness = 1,
								Transparency = 0.5,
								Parent = cheat.card,
							})

							neowise:Create("UIPadding", {
								PaddingLeft = UDim.new(0, cardPaddingX),
								PaddingRight = UDim.new(0, cardPaddingX),
								PaddingTop = UDim.new(0, cardPaddingY),
								PaddingBottom = UDim.new(0, cardPaddingY),
								Parent = cheat.card,
							})

							neowise:Create("UIListLayout", {
								FillDirection = Enum.FillDirection.Vertical,
								HorizontalAlignment = Enum.HorizontalAlignment.Center,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, thumbGap),
								Parent = cheat.card,
							})

							local thumb = neowise:Create("Frame", {
								Name = "Thumb",
								BackgroundTransparency = 1,
								ClipsDescendants = true,
								Size = UDim2.fromOffset(thumbSize, thumbSize),
								LayoutOrder = 1,
								ZIndex = 2,
								Parent = cheat.card,
							})

							neowise:Create("UICorner", {
								CornerRadius = UDim.new(0, 8 * SCALE),
								Parent = thumb,
							})

							cheat.image = neowise:Create("ImageLabel", {
								Name = "Image",
								AnchorPoint = Vector2.new(0.5, 0.5),
								BackgroundTransparency = 1,
								Position = UDim2.fromScale(0.5, 0.5),
								Size = UDim2.new(1, -8 * SCALE, 1, -8 * SCALE),
								Image = data.image or neowise.icons.monsters,
								ScaleType = Enum.ScaleType.Fit,
								ZIndex = 3,
								Parent = thumb,
							})

							local textColumn = neowise:Create("Frame", {
								Name = "TextColumn",
								BackgroundTransparency = 1,
								Size = UDim2.new(1, 0, 0, nameHeight + textGap + timerHeight),
								LayoutOrder = 2,
								ZIndex = 2,
								Parent = cheat.card,
							})

							neowise:Create("UIListLayout", {
								FillDirection = Enum.FillDirection.Vertical,
								HorizontalAlignment = Enum.HorizontalAlignment.Center,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, textGap),
								Parent = textColumn,
							})

							cheat.nameLabel = neowise:Create("TextLabel", {
								Name = "MonsterName",
								BackgroundTransparency = 1,
								Size = UDim2.new(1, 0, 0, nameHeight),
								FontFace = neowise.fonts.Inter_SemiBold,
								Text = name,
								TextColor3 = neowise.theme.text_title,
								TextSize = 12 * SCALE,
								TextXAlignment = Enum.TextXAlignment.Center,
								TextTruncate = Enum.TextTruncate.AtEnd,
								LayoutOrder = 1,
								ZIndex = 2,
								Parent = textColumn,
							})

							local statusRow = neowise:Create("Frame", {
								Name = "StatusRow",
								BackgroundTransparency = 1,
								Size = UDim2.new(1, 0, 0, timerHeight),
								LayoutOrder = 2,
								ZIndex = 2,
								Parent = textColumn,
							})

							neowise:Create("UIListLayout", {
								FillDirection = Enum.FillDirection.Horizontal,
								HorizontalAlignment = Enum.HorizontalAlignment.Center,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								Padding = UDim.new(0, 4 * SCALE),
								SortOrder = Enum.SortOrder.LayoutOrder,
								Parent = statusRow,
							})

							cheat.statusDot = neowise:Create("Frame", {
								Name = "StatusDot",
								BackgroundColor3 = neowise.theme.text_dim,
								Size = UDim2.fromOffset(6 * SCALE, 6 * SCALE),
								LayoutOrder = 1,
								ZIndex = 2,
								Parent = statusRow,
							})

							neowise:Create("UICorner", {
								CornerRadius = UDim.new(1, 0),
								Parent = cheat.statusDot,
							})

							cheat.timerLabel = neowise:Create("TextLabel", {
								Name = "Timer",
								AutomaticSize = Enum.AutomaticSize.X,
								BackgroundTransparency = 1,
								Size = UDim2.new(0, 0, 1, 0),
								FontFace = neowise.fonts.Inter_Medium,
								Text = data.timer or "--:--",
								TextColor3 = neowise.theme.text_dim,
								TextSize = 12 * SCALE,
								TextXAlignment = Enum.TextXAlignment.Left,
								LayoutOrder = 2,
								ZIndex = 2,
								Parent = statusRow,
							})

							local function isCountingDown(value)
								return type(value) == "string" and value:find("^%d+:%d%d$") ~= nil
							end

							cheat.value = data.timer or "--:--"
							cheat.statusDot.BackgroundColor3 = isCountingDown(cheat.value) and COUNTDOWN_COLOR
								or ALIVE_COLOR

							if not isMobile then
								cheat.card.MouseEnter:Connect(function()
									neowise.gs["TweenService"]
										:Create(cardStroke, TweenInfo.new(0.15), { Transparency = 0 })
										:Play()
									neowise.gs["TweenService"]
										:Create(
											cheat.card,
											TweenInfo.new(0.15),
											{ BackgroundColor3 = neowise.theme.accent }
										)
										:Play()
								end)
								cheat.card.MouseLeave:Connect(function()
									neowise.gs["TweenService"]
										:Create(cardStroke, TweenInfo.new(0.15), { Transparency = 0.5 })
										:Play()
									neowise.gs["TweenService"]
										:Create(
											cheat.card,
											TweenInfo.new(0.15),
											{ BackgroundColor3 = neowise.theme.button_background }
										)
										:Play()
								end)
							end

							function cheat:SetValue(value)
								cheat.value = tostring(value)
								cheat.timerLabel.Text = cheat.value
								cheat.statusDot.BackgroundColor3 = isCountingDown(cheat.value) and COUNTDOWN_COLOR
									or ALIVE_COLOR
							end

							function cheat:SetImage(assetId)
								if assetId then
									cheat.image.Image = assetId
								end
							end
						end
					end

					if skin then
						skin.capture(cheat, kind, name, data)
					end
					return cheat
				end

				return sector
			end

			return tab
		end

		return category
	end

	self2.userinterface.Parent = guiPath

	self2.container.Parent = self2.userinterface
	self2.categories.Parent = self2.container
	self2.sidebar.Parent = self2.container
	self2.tip.Parent = self2.container
	self2.mobileToggle.Parent = isMobile and self2.userinterface or nil
	setVisible(true)
	self2.mobileToggle.Visible = false
	sizeWindow()
	layoutWindow()
	self2.ChangeToggleKey(neowiseData.ToggleKey)

	return self2, neowiseData
end

return neowise

end)())
