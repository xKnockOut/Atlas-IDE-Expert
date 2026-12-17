/// <summary>Ziel des Änderungsprotokolls in der IDE: schreibt über Editorpuffer, Formulare oder die Platte
/// zurück.</summary>
/// <remarks>
/// Ziel des Änderungsprotokolls in der IDE (#721): schreibt beim Zurücknehmen
/// und Wiederherstellen dorthin, wo der aktuelle Stand liegt.
///   - Offene Dateien: über ihren Editorpuffer, ein Schreiber für den ganzen
///     geänderten Bereich, also ein Rückgängig-Schritt je Puffer; danach geht
///     Strg+Z dort wie gewohnt.
///   - Formulare im Designer (#402): über den Designer (Ereignis-Zuordnungen
///     wie beim Umbenennen); andere Änderungen lehnt der Designer ab. Den Designer
///     reicht die Kompositionswurzel als Haken herein (FormHooks).
///   - Projektdateien (.dproj, .groupproj): auf die Platte und das Projekt neu
///     laden; mit ungespeicherten Projektänderungen nicht.
///   - Sonst die Platte in der Kodierung der Datei (TAtlasUndoDiskTarget).
/// Neue Dateien trägt es aus dem Projekt aus, schließt sie und verschiebt sie in
/// den Papierkorb (TAtlasIdeUndo.Recycle) oder löscht sie; wiederhergestellte trägt es wieder ins Projekt ein.
/// Erzeugt nur die Kompositionswurzel (TAtlasIdeUndo.TargetFactory). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Adapters.UndoTarget;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Undo.Contract;

type
  TAtlasIdeUndoTarget = class(TInterfacedObject, IAtlasUndoTarget)
  private class var
    FDiskFactory: TAtlasUndoDiskFactory;
    FFormHooks: TAtlasUndoFormHooks;
  private
    FDisk: IAtlasUndoTarget;
    /// <summary>Ersetzt im Puffer ABuffer nur den geänderten Bereich zwischen AOld und ANew, als ein
    /// Rückgängig-Schritt.</summary>
    class procedure WriteBuffer(const ABuffer: IOTAEditBuffer; const AOld, ANew: string); static;
    /// <summary>Projekt der Datei AProject in der IDE; nil, wenn es nicht geladen ist.</summary>
    class function ProjectOf(const AProject: string): IOTAProject; static;
    /// <summary>Schließt das Modul der Datei AFileName in der IDE, falls offen.</summary>
    class procedure CloseFile(const AFileName: string); static;
  public
    /// <summary>Ziel mit Zugriff auf die Platte; Dateien kommen über die IDE ins Projekt und wieder heraus.</summary>
    constructor Create;
    /// <inheritdoc/>
    function Read(const AFileName: string; out AContent: TAtlasTextFileContent): Boolean;
    /// <inheritdoc/>
    procedure Write(const AFileName: string; const AContent: TAtlasTextFileContent);
    /// <inheritdoc/>
    procedure CreateFile(const AFileName, AProject: string; const AContent: TAtlasTextFileContent);
    /// <inheritdoc/>
    procedure RemoveFile(const AFileName, AProject: string; AMode: TAtlasNewFilesMode);
    /// <summary>Legt das Plattenziel an; setzt die Kompositionswurzel (TAtlasUndoDiskTarget).</summary>
    class property DiskFactory: TAtlasUndoDiskFactory read FDiskFactory write FDiskFactory;
    /// <summary>Formulare im Designer lesen und ändern; ohne Haken gelten Formulare als nicht offen.</summary>
    class property FormHooks: TAtlasUndoFormHooks read FFormHooks write FFormHooks;
  end;

implementation

uses
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Platform.Undo.Changes,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TUndoTargetText = (ProjectHasUnsavedChangesPlease, OpenInTheDesignerThere, ReadOnly);
{$SCOPEDENUMS OFF}

const
  /// <summary>Programmierfehler beim Zusammenstecken, nie beim Benutzer.</summary>
  cNoDiskTarget = 'Atlas: Plattenziel des Änderungsprotokolls nicht eingesetzt.'; // german-ok Programmierfehler
  cTexts: array[TAtlasLanguage, TUndoTargetText] of string = (
    ('Projekt hat ungespeicherte Änderungen; bitte erst speichern',
     'im Designer offen; dort ändert Atlas nur Ereignis-Zuordnungen und Eigenschaften (%s)',
     'schreibgeschützt'),
    ('project has unsaved changes; please save first',
     'open in the designer; there Atlas only changes event assignments and properties (%s)',
     'read-only'));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TUndoTargetText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

{ TAtlasIdeUndoTarget }

constructor TAtlasIdeUndoTarget.Create;
var
  mHooks: TAtlasUndoDiskHooks;
begin
  inherited Create;
  mHooks.OnAddToProject :=
    procedure(const AFileName, AProject: string)
    var
      Project: IOTAProject;
    begin
      Project := ProjectOf(AProject);
      if Project <> nil then
      begin
        Project.AddFile(AFileName, SameText(ExtractFileExt(AFileName), '.pas'));
      end;
    end;
  mHooks.OnRemoveFromProject :=
    procedure(const AFileName, AProject: string)
    var
      Project: IOTAProject;
    begin
      Project := ProjectOf(AProject);
      if Project <> nil then
      begin
        Project.RemoveFile(AFileName);
      end;
    end;
  mHooks.OnRecycle :=
    procedure(AFileName: string)
    begin
      TAtlasIdeUndo.Recycle(AFileName);
    end;
  if not Assigned(FDiskFactory) then
  begin
    raise EInvalidOpException.Create(cNoDiskTarget);
  end;
  FDisk := FDiskFactory(mHooks);
end;

class procedure TAtlasIdeUndoTarget.WriteBuffer(const ABuffer: IOTAEditBuffer; const AOld, ANew: string);
var
  mChange: TLspTextChange;
  mStartOffset: Integer;
begin
  // Nur der geänderte Bereich, ein Rückgängig-Schritt im Puffer.
  mChange := TLspTextChanges.Between(AOld, ANew);
  mStartOffset := TLspTextChanges.OffsetOf(AOld, mChange.StartPos);
  TAtlasEditorSnapshots.ReplaceText(ABuffer, AOld, mStartOffset,
    TLspTextChanges.OffsetOf(AOld, mChange.EndPos) - mStartOffset, mChange.Text);
end;

class function TAtlasIdeUndoTarget.ProjectOf(const AProject: string): IOTAProject;
begin
  Result := nil;
  if AProject <> '' then
  begin
    Supports(TAtlasIdeFiles.ProjectModule(AProject), IOTAProject, Result);
  end;
end;

class procedure TAtlasIdeUndoTarget.CloseFile(const AFileName: string);
var
  mServices: IOTAModuleServices;
  mModule: IOTAModule;
begin
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mModule := mServices.FindModule(AFileName);
  // Inhalt ist geprüft (genau der Stand nach der Aktion); ohne Rückfrage schließen.
  if mModule <> nil then
  begin
    mModule.CloseModule(True);
  end;
end;

/// <summary>Projektdatei: nie als Text; ungespeicherte Projektänderungen nicht verwerfen.</summary>
procedure WriteProjectFile(const ADisk: IAtlasUndoTarget; const AFileName: string;
  const AContent: TAtlasTextFileContent);
var
  mModule: IOTAModule;
  mActions: IOTAActionServices;
begin
  mModule := TAtlasIdeFiles.ProjectModule(AFileName);
  if (mModule <> nil) and TAtlasIdeFiles.ProjectModified(mModule) then
  begin
    raise EInOutError.Create(UiText(TUndoTargetText.ProjectHasUnsavedChangesPlease));
  end;
  ADisk.Write(AFileName, AContent);
  if (mModule <> nil) and Supports(BorlandIDEServices, IOTAActionServices, mActions) then
  begin
    mActions.ReloadFile(AFileName);
  end;
end;

/// <summary>Stand des Formulars im Designer; False ohne Haken oder wenn es dort nicht offen ist.</summary>
function DesignerText(const AFileName: string; out AText: string): Boolean;
begin
  Result := Assigned(TAtlasIdeUndoTarget.FormHooks.CurrentText) and
    TAtlasIdeUndoTarget.FormHooks.CurrentText(AFileName, AText);
end;

/// <summary>Wie beim Umbenennen (#402): Im Designer setzt Atlas Ereignis-Zuordnungen und Eigenschaften (#309).
/// False, wenn das Formular nicht offen ist; sonst geschrieben oder eine Ausnahme mit dem Grund.</summary>
function WriteDesignerForm(const AFileName: string; const AContent: TAtlasTextFileContent): Boolean;
var
  mOld, mReason: string;
  mUnsupported: Boolean;
begin
  Result := DesignerText(AFileName, mOld);
  if not Result then
  begin
    Exit;
  end;
  mReason := TAtlasIdeUndoTarget.FormHooks.Apply(AFileName, mOld, AContent.Text, mUnsupported);
  if mUnsupported then
  begin
    raise EInOutError.CreateFmt(UiText(TUndoTargetText.OpenInTheDesignerThere), [mReason]);
  end;
  if mReason <> '' then
  begin
    raise EInOutError.Create(mReason);
  end;
end;

function TAtlasIdeUndoTarget.Read(const AFileName: string; out AContent: TAtlasTextFileContent): Boolean;
var
  mBuffer: IOTAEditBuffer;
  mText: string;
begin
  if not TAtlasIdeFiles.IsProjectFile(AFileName) then
  begin
    mBuffer := TAtlasIdeFiles.BufferOf(AFileName);
    if mBuffer <> nil then
    begin
      AContent := TAtlasIdeFiles.DiskEncoding(AFileName);
      AContent.Text := TAtlasEditorBuffer.Text(mBuffer);
      Exit(True);
    end;
    // Formular im Designer: der Stand des Designers, nicht die Datei.
    if DesignerText(AFileName, mText) then
    begin
      AContent := TAtlasIdeFiles.DiskEncoding(AFileName);
      AContent.Text := mText;
      Exit(True);
    end;
  end;
  Result := FDisk.Read(AFileName, AContent);
end;

procedure TAtlasIdeUndoTarget.Write(const AFileName: string; const AContent: TAtlasTextFileContent);
var
  mBuffer: IOTAEditBuffer;
begin
  if TAtlasIdeFiles.IsProjectFile(AFileName) then
  begin
    WriteProjectFile(FDisk, AFileName, AContent);
    Exit;
  end;
  mBuffer := TAtlasIdeFiles.BufferOf(AFileName);
  if (mBuffer <> nil) and mBuffer.IsReadOnly then
  begin
    raise EInOutError.Create(UiText(TUndoTargetText.ReadOnly));
  end;
  if mBuffer <> nil then
  begin
    WriteBuffer(mBuffer, TAtlasEditorBuffer.Text(mBuffer), AContent.Text);
  end
  else if not WriteDesignerForm(AFileName, AContent) then
  begin
    FDisk.Write(AFileName, AContent);
  end;
end;

procedure TAtlasIdeUndoTarget.CreateFile(const AFileName, AProject: string; const AContent: TAtlasTextFileContent);
begin
  FDisk.CreateFile(AFileName, AProject, AContent);
end;

procedure TAtlasIdeUndoTarget.RemoveFile(const AFileName, AProject: string; AMode: TAtlasNewFilesMode);
begin
  CloseFile(AFileName);
  FDisk.RemoveFile(AFileName, AProject, AMode);
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Base.Adapters.UndoTarget', cTexts[TAtlasLanguage.German], cTexts[TAtlasLanguage.English]);

end.
