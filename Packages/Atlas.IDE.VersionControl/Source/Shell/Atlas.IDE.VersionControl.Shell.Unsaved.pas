/// <summary>Ungespeicherte Dateien der IDE für „Änderungen prüfen“ (#2585): Texte für den Server und ihr
/// Stand.</summary>
/// <remarks>Nur Shell.ChangesCheck ruft sie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.Unsaved;

interface

uses
  Atlas.IDE.VersionControl.ChangesCheck.Contract;

type
  /// <summary>Ungespeicherte Dateien im Editor und im Designer.</summary>
  TAtlasVcsShellUnsaved = class
  public
    /// <summary>Texte ungespeicherter Dateien, die der Server nicht kennt; gleicht vorher die bekannten ab.</summary>
    class function UnsentTexts(const APlan: IAtlasChangesCheckPlan): TArray<TAtlasChangesCheckText>; static;
    /// <summary>Namen der ungespeicherten Dateien und Stand ihrer Puffer. Ein Formular, das schon ungespeichert war,
    /// ändert sich im Designer, ohne dass sich hier etwas ändert.</summary>
    class function EditsKey: string; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Files.DirtyExport,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.VersionControl.Shell.FeatureServices;

{ TAtlasVcsShellUnsaved }

class function TAtlasVcsShellUnsaved.UnsentTexts(const APlan: IAtlasChangesCheckPlan): TArray<TAtlasChangesCheckText>;
var
  mEdits: IAtlasCodeEdits;
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  mEdits := TAtlasVcsFeatureServices.CodeEdits;
  if (mEdits = nil) or (TAtlasIdeHost.ActiveSession = nil) then
  begin
    Exit;
  end;
  mEdits.SyncOpenBuffers;
  mFiles := APlan.Unsent(TAtlasDirtyExport.ModifiedFiles, TAtlasIdeHost.ActiveSession.SyncedFiles);
  SetLength(Result, Length(mFiles));
  for mIndex := 0 to High(mFiles) do
  begin
    Result[mIndex].FileName := mFiles[mIndex];
    Result[mIndex].Text := mEdits.CurrentText(mFiles[mIndex]);
  end;
end;

class function TAtlasVcsShellUnsaved.EditsKey: string;
var
  mBuffers: TArray<IOTAEditBuffer>;
  mView: IOTAEditView;
  mParts: TArray<string>;
  mIndex, mFiles: Integer;
begin
  mParts := TAtlasDirtyExport.ModifiedFiles;
  mFiles := Length(mParts);
  mBuffers := TAtlasIdeFiles.ModifiedBuffers;
  SetLength(mParts, mFiles + Length(mBuffers));
  for mIndex := 0 to High(mBuffers) do
  begin
    mView := mBuffers[mIndex].TopView;
    if mView <> nil then
    begin
      mParts[mFiles + mIndex] := UIntToStr(TAtlasEditorSnapshots.Get(mView).Version);
    end;
  end;
  Result := string.Join(sLineBreak, mParts);
end;

end.
