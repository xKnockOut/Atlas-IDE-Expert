/// <summary>„Doku anlegen“ im Fenster „Atlas-Doku“: fügt das Gerüst über die Änderungen am Code von Base ein.</summary>
/// <remarks>
/// Holt IAtlasCodeEdits aus der Registry (#2430); fehlt der Beitrag, nennt die Meldung ihn. Eine nicht offene Datei
/// öffnet Base dafür im Editor. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Help.Core.DocInsert;

interface

type
  TAtlasHelpDocInsert = class
  public
    /// <summary>ALines vor Zeile ALine (1-basiert) von AFileName einfügen, rückgängig unter dem Namen AUndoName; bei
    /// False steht der Grund in AError.</summary>
    class function Insert(const AFileName: string; ALine: Integer; const ALines: TArray<string>;
      const AUndoName: string; out AError: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions;

class function TAtlasHelpDocInsert.Insert(const AFileName: string; ALine: Integer; const ALines: TArray<string>;
  const AUndoName: string; out AError: string): Boolean;
var
  mEdits: IAtlasCodeEdits;
  mEdit: TLspWorkspaceEdit;
  mResult: TAtlasWorkspaceEditResult;
begin
  AError := '';
  mEdits := nil;
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasCodeEdits, mEdits) or (mEdits = nil) then
  begin
    AError := 'IAtlasCodeEdits';
    Exit(False);
  end;
  mEdit := Default(TLspWorkspaceEdit);
  SetLength(mEdit.Files, 1);
  mEdit.Files[0].FileName := AFileName;
  SetLength(mEdit.Files[0].Edits, 1);
  mEdit.Files[0].Edits[0].StartPos := TLspTextPosition.Create(ALine - 1, 0);
  mEdit.Files[0].Edits[0].EndPos := TLspTextPosition.Create(ALine - 1, 0);
  mEdit.Files[0].Edits[0].NewText := string.Join(#13#10, ALines) + #13#10;
  mResult := mEdits.Apply(mEdit, TAtlasUnopenedPolicy.OpenInEditor, AUndoName);
  AError := mResult.Error;
  Result := AError = '';
end;

end.
