/// <summary>Befehle des Ergebnisfensters, Entscheidungen ohne IDE.</summary>
/// <remarks>
/// Befehle des Ergebnisfensters (#400), Entscheidungen ohne IDE (#1967):
/// - Spot: Stelle und Bezeichner am Cursor aus dem Editortext (Cursor 1-basiert,
///   Spalte mit Tabs wie im Editor); False, wenn die Zeile fehlt.
/// - Found: Was nach „Implementierungen suchen“ geschieht: nichts gefunden
///   (Meldung), genau eine (gleich hinspringen) oder eine Liste.
/// - SymbolCommands: Zeilen der Symbolsuche, Kennung ist der Index.
/// </remarks>
unit Atlas.Plugin.Results.Plan;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Commands.Palette;

type
  TAtlasResultsSpot = record
    /// <summary>Zeile und Zeichen, 0-basiert.</summary>
    Line: Integer;
    Character: Integer;
    Name: string;
  end;

  TAtlasResultsFound = (Nothing, Jump, List);

  TAtlasResultsPlan = record
  public const
    cContainerSeparator = ' · ';
  public
    /// <summary>Stelle und Bezeichner am Cursor ACursorLine/ACursorColumn (1-basiert, Tabs nach ATabWidth); False ohne
    /// Zeile.</summary>
    class function Spot(const AText: string; ACursorLine, ACursorColumn, ATabWidth: Integer;
      out ASpot: TAtlasResultsSpot): Boolean; static;
    /// <summary>Was nach der Suche geschieht: nichts gefunden, genau einer (springen) oder eine Liste.</summary>
    class function Found(ACount: Integer): TAtlasResultsFound; static;
    /// <summary>Zeilen der Symbolsuche; Kennung ist der Index in ASymbols.</summary>
    class function SymbolCommands(const ASymbols: TArray<TAtlasSymbol>): TArray<TAtlasCommand>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Word,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Plugin.Results.Model;

class function TAtlasResultsPlan.Spot(const AText: string; ACursorLine, ACursorColumn, ATabWidth: Integer;
  out ASpot: TAtlasResultsSpot): Boolean;
var
  mLines: TArray<string>;
  mFirst, mLast: Integer;
begin
  ASpot := Default(TAtlasResultsSpot);
  mLines := AText.Split([#13#10, #10]);
  if (ACursorLine < 1) or (ACursorLine > Length(mLines)) then
  begin
    Exit(False);
  end;
  ASpot.Line := ACursorLine - 1;
  ASpot.Character := TLspSessionJson.ColumnToIndex(mLines[ASpot.Line], ACursorColumn, ATabWidth);
  mFirst := TAtlasWord.StartBefore(mLines[ASpot.Line], ASpot.Character);
  mLast := TAtlasWord.EndAfter(mLines[ASpot.Line], ASpot.Character);
  ASpot.Name := Copy(mLines[ASpot.Line], mFirst + 1, mLast - mFirst);
  Result := True;
end;

class function TAtlasResultsPlan.Found(ACount: Integer): TAtlasResultsFound;
begin
  if ACount = 0 then
  begin
    Result := TAtlasResultsFound.Nothing;
  end
  else if ACount = 1 then
  begin
    Result := TAtlasResultsFound.Jump;
  end
  else
  begin
    Result := TAtlasResultsFound.List;
  end;
end;

class function TAtlasResultsPlan.SymbolCommands(const ASymbols: TArray<TAtlasSymbol>): TArray<TAtlasCommand>;
var
  mIndex: Integer;
  mCommand: TAtlasCommand;
begin
  Result := nil;
  for mIndex := 0 to High(ASymbols) do
  begin
    mCommand := Default(TAtlasCommand);
    mCommand.Id := IntToStr(mIndex);
    mCommand.Caption := ASymbols[mIndex].Name;
    mCommand.Path := ExtractFileName(ASymbols[mIndex].FileName);
    if ASymbols[mIndex].Container <> '' then
    begin
      mCommand.Path := ASymbols[mIndex].Container + cContainerSeparator + mCommand.Path;
    end;
    mCommand.ShortCut := TAtlasResults.SymbolBadge(ASymbols[mIndex].Kind);
    Result := Result + [mCommand];
  end;
end;

end.
