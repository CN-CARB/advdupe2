function AdvDupe2.ReceiveFile(data, autoSave)
	AdvDupe2.RemoveProgressBar()
	if not data then
		AdvDupe2.Notify("File was not saved! (No data)",NOTIFY_ERROR,5)
		return
	end
	local path
	if autoSave then
		if(LocalPlayer():GetInfo("advdupe2_auto_save_overwrite")~="0")then
			path = AdvDupe2.GetFilename(AdvDupe2.AutoSavePath, true)
		else
			path = AdvDupe2.GetFilename(AdvDupe2.AutoSavePath)
		end
	else
		path = AdvDupe2.GetFilename(AdvDupe2.SavePath)
	end

	path = AdvDupe2.SanitizeFilename(path)
	local dupefile = file.Open(path, "wb", "DATA")
	if not dupefile then
		AdvDupe2.Notify("File was not saved! (Could not open file for writing)",NOTIFY_ERROR,5)
		return
	end
	dupefile:Write(data)
	dupefile:Close()

	local errored = false
	if(LocalPlayer():GetInfo("advdupe2_debug_openfile")=="1")then
		if(not file.Exists(path, "DATA"))then AdvDupe2.Notify("File does not exist", NOTIFY_ERROR) return end

		local readFile = file.Open(path, "rb", "DATA")
		if not readFile then AdvDupe2.Notify("File could not be read", NOTIFY_ERROR) return end
		local readData = readFile:Read(readFile:Size())
		readFile:Close()
		local success, dupe, _info, _moreinfo = AdvDupe2.Decode(readData)
		if(success)then
			AdvDupe2.Notify("DEBUG CHECK: File successfully opens. No EOF errors.")
		else
			AdvDupe2.Notify("DEBUG CHECK: " .. dupe, NOTIFY_ERROR)
			errored = true
		end
	end

	local filename = string.StripExtension(string.GetFileFromFilename( path ))
	if autoSave then
		if(IsValid(AdvDupe2.FileBrowser.AutoSaveNode))then
			local add = true
			for i=1, #AdvDupe2.FileBrowser.AutoSaveNode.Files do
				if(filename==AdvDupe2.FileBrowser.AutoSaveNode.Files[i].Label:GetText())then
					add=false
					break
				end
			end
			if(add)then
				AdvDupe2.FileBrowser.AutoSaveNode:AddFile(filename)
				AdvDupe2.FileBrowser.Browser.pnlCanvas:Sort(AdvDupe2.FileBrowser.AutoSaveNode)
			end
		end
	else
		AdvDupe2.FileBrowser.Browser.pnlCanvas.ActionNode:AddFile(filename)
		AdvDupe2.FileBrowser.Browser.pnlCanvas:Sort(AdvDupe2.FileBrowser.Browser.pnlCanvas.ActionNode)
	end
	if not errored then
		AdvDupe2.Notify("File successfully saved!",NOTIFY_GENERIC, 5)
	end
end

hook.Add("ExpressLoaded", "AdvDupe2_ExpressReceivers", function()
	express.Receive("advdupe2_download", function(download)
		AdvDupe2.TransferState = {Type = "Downloading", Name = "", StartTime = CurTime()}
		AdvDupe2.ReceiveFile(download[1], download[2])
		AdvDupe2.TransferState = nil
	end)
end)

AdvDupe2.Uploading = false
AdvDupe2.TransferState = nil
function AdvDupe2.ClearFileUpload()
	AdvDupe2.Uploading = false
	AdvDupe2.TransferState = nil
	AdvDupe2.RemoveProgressBar()
end

function AdvDupe2.SendFile(name, data)
	if(not express)then
		AdvDupe2.Notify("gm_express is not installed, cannot upload file!", NOTIFY_ERROR, 5)
		return
	end
	if(#data > AdvDupe2.MaxDupeSize)then
		AdvDupe2.Notify("Duplicator filesize is too big! (max " .. math.floor(AdvDupe2.MaxDupeSize / 1024 / 1024) .. " MB)", NOTIFY_ERROR, 5)
		return
	end

	AdvDupe2.Uploading = true
	AdvDupe2.TransferState = {Type = "Uploading", Name = name, StartTime = CurTime()}

	local ok, err = pcall(express.Send, "advdupe2_upload", {name, data}, AdvDupe2.ClearFileUpload)
	if(not ok)then
		AdvDupe2.ClearFileUpload()
		AdvDupe2.Notify("Upload failed: " .. tostring(err), NOTIFY_ERROR, 5)
	end
end

hook.Add("Think", "AdvDupe2_TransferFailsafe", function()
	if(AdvDupe2.Uploading and AdvDupe2.TransferState and CurTime() - AdvDupe2.TransferState.StartTime > 30)then
		AdvDupe2.ClearFileUpload()
		AdvDupe2.Notify("Upload timed out or failed. State reset.", NOTIFY_ERROR, 5)
	end
end)

function AdvDupe2.UploadFile(ReadPath, ReadArea)
	if AdvDupe2.Uploading then
		AdvDupe2.Notify("Already uploading a file, please wait...", NOTIFY_ERROR)
		return
	end
	if(ReadArea==0)then
		ReadPath = AdvDupe2.DataFolder.."/"..ReadPath..".txt"
	elseif(ReadArea==1)then
		ReadPath = AdvDupe2.DataFolder.."/-Public-/"..ReadPath..".txt"
	else
		ReadPath = "adv_duplicator/"..ReadPath..".txt"
	end

	if(not file.Exists(ReadPath, "DATA"))then AdvDupe2.Notify("File does not exist", NOTIFY_ERROR) return end

	local read = file.Read(ReadPath)
	if not read then AdvDupe2.Notify("File could not be read", NOTIFY_ERROR) return end
	local name = string.Explode("/", ReadPath)
	name = name[#name]
	name = string.sub(name, 1, #name-4)

	local success, dupe, info, moreinfo = AdvDupe2.Decode(read)
	if(success)then
		AdvDupe2.SendFile(name, read)

		AdvDupe2.LoadGhosts(dupe, info, moreinfo, name)
	else
		AdvDupe2.Notify("File could not be decoded. ("..dupe..") Upload Canceled.", NOTIFY_ERROR)
	end
end
