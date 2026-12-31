/// <summary>Verursachende Änderungsblöcke als Bearbeitung zurücknehmen.</summary>
/// <remarks>
/// „Block zurücknehmen“ (#4003): baut aus den verursachenden Blöcken eine Bearbeitung, die ihre neuen Zeilen durch die
/// alten ersetzt. Steht an einer Stelle nicht mehr, was die Suche gesehen hat, entsteht keine Bearbeitung. Anwenden
/// (rückgängig machbar) macht der Aufrufer.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BreakingRevert;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.IDE.Tests.Testing.Internals.BreakingResult;

type
  /// <summary>Was das Zurücknehmen von der IDE wissen muss.</summary>
  TAtlasBreakingSources = record
    /// <summary>Jetziger Text der Datei (offener Puffer, sonst Platte).</summary>
    Text: TFunc<string, string>;
    /// <summary>Ist die Datei seit dem Beginn der Suche unverändert? Sonst können an der Stelle gleich lautende fremde
    /// Zeilen stehen, und die Stelle entfernter Zeilen lässt sich am Text gar nicht prüfen.</summary>
    Untouched: TFunc<string, Boolean>;
  end;

  /// <summary>Bearbeitung zum Zurücknehmen.</summary>
  TAtlasBreakingRevert = class
  public
    /// <summary>Bearbeitung, die ABlocks (Pfade relativ zu ARoot) zurücknimmt. False, wenn eine Datei nicht mehr zur
    /// Suche passt; AOutdated nennt sie.</summary>
    class function TryBuild(const ARoot: string; const ABlocks: TArray<TAtlasBreakingBlock>;
      const ASources: TAtlasBreakingSources; out AEdit: TLspWorkspaceEdit; out AOutdated: string): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Lsp.Contract;

/// <summary>Stehen die neuen Zeilen von ABlock noch an ihrer Stelle in ALines?</summary>
function StillThere(const ABlock: TAtlasBreakingBlock; const ALines: TArray<string>): Boolean;
var
  mIndex: Integer;
  mStart: Integer;
begin
  mStart := ABlock.Line - 1;
  Result := not ABlock.WholeFile and (mStart >= 0) and (mStart + Length(ABlock.NewLines) <= Length(ALines));
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ABlock.NewLines) do
  begin
    if ALines[mStart + mIndex] <> ABlock.NewLines[mIndex] then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Ersetzung der neuen durch die alten Zeilen von ABlock in ALines mit dem Zeilenumbruch ABreak.</summary>
function EditOf(const ABlock: TAtlasBreakingBlock; const ALines: TArray<string>; const ABreak: string):
  TLspTextEdit;
var
  mStart, mEnd: Integer;
begin
  mStart := ABlock.Line - 1;
  mEnd := mStart + Length(ABlock.NewLines);
  Result.NewText := TTextLines.JoinLines(ABlock.OldLines, ABreak);
  if mEnd <= High(ALines) then
  begin
    Result.StartPos := TLspTextPosition.Create(mStart, 0);
    Result.EndPos := TLspTextPosition.Create(mEnd, 0);
    if ABlock.OldLines <> nil then
    begin
      Result.NewText := Result.NewText + ABreak;
    end;
    Exit;
  end;
  // Bis zum Ende der Datei: Danach steht kein Umbruch, er gehört zur Zeile davor.
  Result.StartPos := TLspTextPosition.Create(0, 0);
  Result.EndPos := TLspTextPosition.Create(High(ALines), Length(ALines[High(ALines)]));
  if mStart > 0 then
  begin
    Result.StartPos := TLspTextPosition.Create(mStart - 1, Length(ALines[mStart - 1]));
    if ABlock.OldLines <> nil then
    begin
      Result.NewText := ABreak + Result.NewText;
    end;
  end;
end;

/// <summary>Dateien der Blöcke ABlocks, jede einmal, in ihrer Reihenfolge.</summary>
function FilesOf(const ABlocks: TArray<TAtlasBreakingBlock>): TArray<string>;
var
  mBlock: TAtlasBreakingBlock;
begin
  Result := nil;
  for mBlock in ABlocks do
  begin
    if not MatchStr(mBlock.FileName, Result) then
    begin
      Result := Result + [mBlock.FileName];
    end;
  end;
end;

/// <summary>Änderungen an der Datei AFile (Name gesetzt) für ihre Blöcke unter ABlocks; False, wenn sie nicht mehr zur
/// Suche passt.</summary>
function TryFile(const AName: string; const ABlocks: TArray<TAtlasBreakingBlock>;
  const ASources: TAtlasBreakingSources; var AFile: TLspFileEdits): Boolean;
var
  mBlock: TAtlasBreakingBlock;
  mLines: TArray<string>;
  mBreak: string;
begin
  if not ASources.Untouched(AFile.FileName) then
  begin
    Exit(False);
  end;
  mLines := TTextLines.SplitLines(ASources.Text(AFile.FileName), mBreak);
  for mBlock in ABlocks do
  begin
    if not TPathKeys.Same(mBlock.FileName, AName) then
    begin
      Continue;
    end;
    if not StillThere(mBlock, mLines) then
    begin
      Exit(False);
    end;
    AFile.Edits := AFile.Edits + [EditOf(mBlock, mLines, mBreak)];
  end;
  Result := True;
end;

{ TAtlasBreakingRevert }

class function TAtlasBreakingRevert.TryBuild(const ARoot: string; const ABlocks: TArray<TAtlasBreakingBlock>;
  const ASources: TAtlasBreakingSources; out AEdit: TLspWorkspaceEdit; out AOutdated: string): Boolean;
var
  mName: string;
  mFile: TLspFileEdits;
begin
  AEdit := Default(TLspWorkspaceEdit);
  AOutdated := '';
  for mName in FilesOf(ABlocks) do
  begin
    mFile := Default(TLspFileEdits);
    mFile.FileName := IncludeTrailingPathDelimiter(ARoot) + mName.Replace('/', PathDelim);
    if not TryFile(mName, ABlocks, ASources, mFile) then
    begin
      AOutdated := mName;
      AEdit := Default(TLspWorkspaceEdit);
      Exit(False);
    end;
    AEdit.Files := AEdit.Files + [mFile];
  end;
  Result := AEdit.Files <> nil;
end;

end.
