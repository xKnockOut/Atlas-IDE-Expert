/// <summary>Werttypen eines WorkspaceEdit als Contract, damit Contracts anderer Features sie führen dürfen.</summary>
/// <remarks>
/// Werttypen eines WorkspaceEdit (#397, #721, #1119) als Contract, damit Contracts anderer Features sie führen dürfen
/// (#3093). Lesen aus JSON und Anwenden auf Texte bleiben in Atlas.Plugin.Lsp.WorkspaceEdits, das die Typen als
/// Alias weiterführt.
/// </remarks>
unit Atlas.Plugin.Lsp.Contract.WorkspaceEdits;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Lsp.Contract;

type
  /// <summary>Änderung als Zeichenbereich (0-basiert, Ende ausschließlich) in einem bestimmten Text.</summary>
  TLspTextRange = record
    StartOffset: Integer;
    EndOffset: Integer;
    NewText: string;
  end;

  TLspFileEdits = record
    FileName: string;
    Edits: TArray<TLspTextEdit>;
  end;

{$SCOPEDENUMS ON}
  TLspFileOperationKind = (Create, Rename, Delete);
{$SCOPEDENUMS OFF}

  /// <summary>Dateioperation aus documentChanges (CreateFile, RenameFile, DeleteFile).</summary>
  TLspFileOperation = record
    Kind: TLspFileOperationKind;
    /// <summary>Anlegen, Löschen: die Datei; Umbenennen: der alte Name.</summary>
    FileName: string;
    /// <summary>Nur Umbenennen: der neue Name.</summary>
    NewFileName: string;
    /// <summary>Anlegen, Umbenennen: vorhandene Zieldatei überschreiben.</summary>
    Overwrite: Boolean;
    /// <summary>Anlegen, Umbenennen: vorhandene Zieldatei lassen und nichts tun.</summary>
    IgnoreIfExists: Boolean;
    /// <summary>Löschen: fehlende Datei ist kein Fehler.</summary>
    IgnoreIfNotExists: Boolean;
    /// <summary>Löschen: Ordner samt Inhalt (führt Atlas nicht aus).</summary>
    Recursive: Boolean;
    /// <summary>Anlegen: Die neue Datei bekommt Encoding (#4005); sonst UTF-8 mit BOM.</summary>
    HasEncoding: Boolean;
    /// <summary>Anlegen: Kodierung und Codepage; der Text zählt nicht.</summary>
    Encoding: TAtlasTextFileContent;
  end;

  /// <summary>Erschlossene Stelle, die das Umbenennen nicht ändert (#1119).</summary>
  TLspUnchangedPlace = record
    FileName: string;
    /// <summary>0-basiert.</summary>
    Line: Integer;
    Character: Integer;
    Confidence: TAtlasConfidence;
  end;

  /// <summary>Kodierung, in der eine vorhandene Datei geschrieben wird (#4005).</summary>
  TLspFileEncoding = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    /// <summary>Kodierung und Codepage; der Text zählt nicht.</summary>
    Encoding: TAtlasTextFileContent;
  end;

  TLspWorkspaceEdit = record
    Files: TArray<TLspFileEdits>;
    /// <summary>atlasUnchanged der Antwort auf textDocument/rename (#1119); sonst leer.</summary>
    Unchanged: TArray<TLspUnchangedPlace>;
    /// <summary>Dateioperationen in der Reihenfolge des Servers (#721).</summary>
    Operations: TArray<TLspFileOperation>;
    /// <summary>Dateioperationen, die Atlas nicht lesen kann (unbekannte Art, fehlende Adresse).</summary>
    Unsupported: Integer;
    /// <summary>Rücknahme (#4005): Die Änderungen gelten genau so, wie sie hier stehen, auch an Projektdateien, und
    /// neue Dateien kommen in kein Projekt. Vorgabe False: Eine neue Unit trägt die IDE ein (#274).</summary>
    Verbatim: Boolean;
    /// <summary>Andere Kodierung für vorhandene Dateien, die Atlas auf die Platte schreibt (#4005); in der Regel leer:
    /// Dann bleibt die der Datei. Im Editor bestimmt die IDE die Kodierung.</summary>
    Encodings: TArray<TLspFileEncoding>;
    /// <summary>Zahl der Textänderungen über alle Dateien.</summary>
    function EditCount: Integer;
    /// <summary>Keine Textänderungen und keine Dateioperationen?</summary>
    function IsEmpty: Boolean;
    /// <summary>Erste geänderte .dproj; '' ohne.</summary>
    function ProjectFile: string;
    /// <summary>Ohne die Änderungen an AProject (.dproj) und seiner Hauptdatei (.dpr, .dpk).</summary>
    function WithoutProject(const AProject: string): TLspWorkspaceEdit;
    /// <summary>Eintrag von AFileName in Encodings; False ohne.</summary>
    function TryEncodingOf(const AFileName: string; out AEncoding: TAtlasTextFileContent): Boolean;
  end;

implementation

{ TLspWorkspaceEdit }

function TLspWorkspaceEdit.EditCount: Integer;
var
  mFileEdits: TLspFileEdits;
begin
  Result := 0;
  for mFileEdits in Files do
  begin
    Inc(Result, Length(mFileEdits.Edits));
  end;
end;

function TLspWorkspaceEdit.IsEmpty: Boolean;
begin
  Result := (EditCount = 0) and (Length(Operations) = 0);
end;

function TLspWorkspaceEdit.ProjectFile: string;
var
  mFileEdits: TLspFileEdits;
begin
  Result := '';
  for mFileEdits in Files do
  begin
    if SameText(ExtractFileExt(mFileEdits.FileName), '.dproj') then
    begin
      Exit(mFileEdits.FileName);
    end;
  end;
end;

function TLspWorkspaceEdit.WithoutProject(const AProject: string): TLspWorkspaceEdit;
var
  mFileEdits: TLspFileEdits;
begin
  Result := Self;
  Result.Files := nil;
  for mFileEdits in Files do
  begin
    if not SameText(mFileEdits.FileName, AProject) and
      not SameText(mFileEdits.FileName, ChangeFileExt(AProject, '.dpr')) and
      not SameText(mFileEdits.FileName, ChangeFileExt(AProject, '.dpk')) then
    begin
      Result.Files := Result.Files + [mFileEdits];
    end;
  end;
end;

function TLspWorkspaceEdit.TryEncodingOf(const AFileName: string; out AEncoding: TAtlasTextFileContent): Boolean;
var
  mEncoding: TLspFileEncoding;
begin
  AEncoding := Default(TAtlasTextFileContent);
  Result := False;
  for mEncoding in Encodings do
  begin
    if SameText(mEncoding.FileName, AFileName) then
    begin
      AEncoding := mEncoding.Encoding;
      Result := True;
    end;
  end;
end;

end.
