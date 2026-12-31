/// <summary>Textänderung an einem Block der Änderungsmarken als Änderung einer Datei.</summary>
/// <remarks>
/// Brücke zwischen den Änderungsmarken (#507) und der Übernahme in den Puffer (#397): Zurücksetzen und Wieder-Anwenden
/// (#898) rechnen mit TAtlasLineEdit, eingesetzt wird über IAtlasCodeEdits als TLspWorkspaceEdit.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Edits;

interface

uses
  Atlas.Plugin.Editor.LineChanges,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits;

type
  /// <summary>Wandelt Textänderungen der Änderungsmarken um.</summary>
  TAtlasLineEdits = class
  public
    /// <summary>AEdit als einzige Änderung von AFileName.</summary>
    class function InFile(const AFileName: string; const AEdit: TAtlasLineEdit): TLspWorkspaceEdit; static;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract;

{ TAtlasLineEdits }

class function TAtlasLineEdits.InFile(const AFileName: string; const AEdit: TAtlasLineEdit): TLspWorkspaceEdit;
var
  mFileEdits: TLspFileEdits;
  mTextEdit: TLspTextEdit;
begin
  mTextEdit := Default(TLspTextEdit);
  mTextEdit.StartPos := TLspTextPosition.Create(AEdit.StartLine, AEdit.StartCharacter);
  mTextEdit.EndPos := TLspTextPosition.Create(AEdit.EndLine, AEdit.EndCharacter);
  mTextEdit.NewText := AEdit.NewText;
  mFileEdits := Default(TLspFileEdits);
  mFileEdits.FileName := AFileName;
  mFileEdits.Edits := [mTextEdit];
  Result := Default(TLspWorkspaceEdit);
  Result.Files := [mFileEdits];
end;

end.
