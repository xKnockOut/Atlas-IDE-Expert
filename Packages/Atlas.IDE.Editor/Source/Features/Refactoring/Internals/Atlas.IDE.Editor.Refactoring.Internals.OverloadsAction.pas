/// <summary>Überladung anlegen, als Weiterleitung oder Kopie, mit Platzhaltern für die neuen Parameter.</summary>
/// <remarks>
/// Überladung anlegen (#674): Der Server bietet „Überladung anlegen (als
/// Weiterleitung)“ und „Überladung anlegen (Kopie)“ als Client-Befehl
/// atlas.createOverload mit URI, Position und Art an. Atlas holt das
/// WorkspaceEdit samt Platzhaltern (atlas.server.createOverload), wendet es
/// als einen Rückgängig-Schritt an und startet in der Ansicht der Datei den
/// Platzhalter-Modus (#51): erst die Parameterliste der neuen Überladung (in
/// Deklaration und Implementierung verknüpft), dann Rumpf bzw. Standardwert;
/// endet der Modus regulär, bleibt es bei einem Rückgängig-Schritt. Ein Grund
/// dagegen kommt als Fehler, Hinweise (override) als Zeile in der
/// Meldungsansicht. Abschaltbar über refactoring.overloads. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.OverloadsAction;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.Snippets,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  /// <summary>Platzhalter-Modus in der aktiven Ansicht der Datei AFileName starten: ABefore = Puffertext vor der
  /// Änderung, AOffset = 0, Offsets der Vorlage im ganzen Text.</summary>
  TAtlasOverloadPlaceholdersProc = reference to procedure(const AFileName, ABefore: string; AOffset: Integer;
    const AExpansion: TAtlasSnippetExpansion);

  TAtlasIdeOverloads = class
  public const
    cClientCommand = 'atlas.createOverload';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position, art]); ASession: laufende Sitzung oder
    /// nil; AMessage: Zeile für die Meldungsansicht; APlaceholders: Platzhalter-Modus (nil = nur Cursor).</summary>
    class procedure Execute(ASession: TLspSession; const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy;
      const AMessage: TProc<string>; const APlaceholders: TAtlasOverloadPlaceholdersProc); static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.JSON,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Editor.Refactoring.Internals.ServerPlaceholders,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.IDE.Editor.Refactoring.Internals.Services,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.Plugin.Lsp.ServerEdits;

const
  cApplyCommand = 'atlas.server.createOverload';
  cTimeoutMs = 15000;

/// <summary>Startet den Platzhalter-Modus, wenn AEdit nur die Datei AFileName der aktiven Ansicht geändert hat.
/// </summary>
procedure StartPlaceholders(const AFileName, ABefore: string; const AEdit: TLspWorkspaceEdit;
  APlaceholders: TJSONValue; const AProc: TAtlasOverloadPlaceholdersProc);
var
  mEditor: IAtlasRefactoringEditor;
  mFileName, mText: string;
  mExpansion: TAtlasSnippetExpansion;
begin
  // Platzhalter nur in der Ansicht der geänderten Datei.
  if (AFileName = '') or (Length(AEdit.Files) <> 1) or not TPathKeys.Same(AEdit.Files[0].FileName, AFileName) then
  begin
    Exit;
  end;
  mEditor := TAtlasRefactoringHost.Services.Editor;
  if (mEditor = nil) or not mEditor.ActiveText(mFileName, mText) or not TPathKeys.Same(mFileName, AFileName) then
  begin
    Exit;
  end;
  mExpansion := TAtlasServerPlaceholders.Expansion(APlaceholders, mText);
  if mExpansion.HasPlaceholders and Assigned(AProc) then
  begin
    AProc(AFileName, ABefore, 0, mExpansion);
  end;
end;

{ TAtlasIdeOverloads }

class procedure TAtlasIdeOverloads.Execute(ASession: TLspSession; const AArgumentsJson: string;
  APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>; const APlaceholders: TAtlasOverloadPlaceholdersProc);
var
  mEditor: IAtlasRefactoringEditor;
  mFileName, mBefore, mWarning: string;
  mPlaceholders: TJSONValue;
  mReply: TAtlasServerEditReply;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  mFileName := '';
  mBefore := '';
  mEditor := TAtlasRefactoringHost.Services.Editor;
  if (mEditor = nil) or not mEditor.ActiveText(mFileName, mBefore) then
  begin
    mFileName := '';
    mBefore := '';
  end;
  mPlaceholders := nil;
  try
    if not TAtlasIdeServerEdit.Fetch(ASession, TAtlasServerEditCommand.Create(cApplyCommand, AArgumentsJson,
      cTimeoutMs, TAtlasRefactoringTextId.OverloadFailed),
      procedure(const AReply: TJSONObject)
      begin
        if AReply.GetValue('placeholders') is TJSONArray then
        begin
          mPlaceholders := AReply.GetValue('placeholders').Clone as TJSONValue;
        end;
      end, AMessage, mReply) then
    begin
      Exit;
    end;
    if mReply.Edit.IsEmpty then
    begin
      AMessage(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.OverloadNothing));
      Exit;
    end;
    if not TAtlasIdeServerEdit.Apply(mReply.Edit, APolicy,
      TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.OverloadTitle), AMessage, mOutcome) then
    begin
      Exit;
    end;
    AMessage(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.OverloadDone));
    for mWarning in mReply.Warnings do
    begin
      AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.OverloadNote, [mWarning]));
    end;
    StartPlaceholders(mFileName, mBefore, mReply.Edit, mPlaceholders, APlaceholders);
  finally
    mPlaceholders.Free;
  end;
end;

end.
