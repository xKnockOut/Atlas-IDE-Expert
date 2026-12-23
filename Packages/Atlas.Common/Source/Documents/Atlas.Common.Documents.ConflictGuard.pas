/// <summary>Sperre für Umbauten an Dateien mit ungelösten Merge-Konflikten.</summary>
/// <remarks>
/// Der Parser liest von einem Konfliktblock nur die eigene Fassung (Atlas.Common.Pascal.ConflictSyntax). Was Umbauten
/// daraus rechnen, kennt die andere Fassung nicht: Ein ersetzter Bereich löscht sie samt Marken, eine neue Einrückung
/// macht die Marken unkenntlich, ein neuer Name fehlt ihr. Alle Wege, auf denen Atlas Quelltext ändert, fragen deshalb
/// hier. Ganze Dateien sperren Blocks und BlocksAny (Umbauten, Formatieren, uses), nur die Stellen am Block Touches
/// (Code-Aktionen, Schnellbefehle). Ausgenommen sind allein die Korrekturen von merge-conflict-marker, die den Konflikt
/// auflösen.</remarks>
unit Atlas.Common.Documents.ConflictGuard;

interface

uses
  Atlas.Common.Documents.Contract;

type
  /// <summary>Fragt, ob ein Merge-Konflikt eine Änderung verbietet.</summary>
  TConflictGuard = class
  public const
    /// <summary>Regel, deren Korrekturen einen Konflikt auflösen und deshalb erlaubt sind.</summary>
    cResolvingRuleId = 'merge-conflict-marker';
  public
    /// <summary>Enthält AText noch Konfliktmarken? Dann nennt AReason den Grund für den Benutzer, sonst ist AReason
    /// leer.</summary>
    class function Blocks(const AText: string; out AReason: string): Boolean; static;
    /// <summary>Enthält eine der Dateien AFileNames (Text über AReadText) noch Konfliktmarken? AReason nennt den Grund
    /// mit den Namen aller solchen Dateien. Nicht lesbare Dateien (etwa neue) zählen nicht.</summary>
    class function BlocksAny(const AFileNames: TArray<string>; const AReadText: TDocumentReadText;
      out AReason: string): Boolean; static;
    /// <summary>Bereiche der Konfliktblöcke in AText, dazu die Zeilen einzelner Marken ohne vollständigen Block.
    /// </summary>
    class function Areas(const AText: string): TArray<TTextRange>; static;
    /// <summary>Berührt eine Änderung aus AEdits einen der Bereiche AAreas (aus Areas)?</summary>
    class function Touches(const AAreas: TArray<TTextRange>; const AEdits: TArray<TTextEdit>): Boolean; overload;
      static;
    /// <summary>Wie oben für den Text AText; AReason nennt dann den Grund wie Blocks.</summary>
    class function Touches(const AText: string; const AEdits: TArray<TTextEdit>; out AReason: string): Boolean;
      overload; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.ConflictMarkers,
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.Common.Documents.ConflictRanges,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen.</summary>
  TConflictGuardText = (File_, Files);

const
  cTexts: array[TConflictGuardText] of TAtlasText = (
    (De: 'Nichts geändert: Die Datei enthält noch ungelöste Merge-Konflikte';
     En: 'Nothing changed: the file still has unresolved merge conflicts'),
    (De: 'Nichts geändert: Noch ungelöste Merge-Konflikte in %s';
     En: 'Nothing changed: still unresolved merge conflicts in %s'));

{ TConflictGuard }

class function TConflictGuard.Blocks(const AText: string; out AReason: string): Boolean;
begin
  AReason := '';
  Result := TConflictMarkers.HasMarkers(AText);
  if Result then
  begin
    AReason := cTexts[TConflictGuardText.File_].Text;
  end;
end;

class function TConflictGuard.BlocksAny(const AFileNames: TArray<string>; const AReadText: TDocumentReadText;
  out AReason: string): Boolean;
var
  mFileName, mText: string;
  mBlocked: TArray<string>;
begin
  AReason := '';
  mBlocked := nil;
  for mFileName in AFileNames do
  begin
    if AReadText(mFileName, mText) and TConflictMarkers.HasMarkers(mText) then
    begin
      mBlocked := mBlocked + [ExtractFileName(mFileName)];
    end;
  end;
  Result := mBlocked <> nil;
  if Result then
  begin
    AReason := cTexts[TConflictGuardText.Files].Fmt([string.Join(', ', mBlocked)]);
  end;
end;

class function TConflictGuard.Areas(const AText: string): TArray<TTextRange>;
var
  mBlock: TConflictBlock;
  mLine: Integer;
begin
  Result := nil;
  for mBlock in TConflictMarkers.Find(AText) do
  begin
    Result := Result + [TConflictRanges.RangeOf(mBlock)];
  end;
  for mLine in TConflictMarkers.StrayLines(AText) do
  begin
    Result := Result + [TTextRange.Create(mLine, 0, mLine, MaxInt)];
  end;
end;

class function TConflictGuard.Touches(const AAreas: TArray<TTextRange>; const AEdits: TArray<TTextEdit>): Boolean;
var
  mArea: TTextRange;
  mEdit: TTextEdit;
begin
  for mArea in AAreas do
  begin
    for mEdit in AEdits do
    begin
      if mArea.Touches(mEdit.Range) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

class function TConflictGuard.Touches(const AText: string; const AEdits: TArray<TTextEdit>;
  out AReason: string): Boolean;
begin
  AReason := '';
  Result := (AEdits <> nil) and Touches(Areas(AText), AEdits);
  if Result then
  begin
    AReason := cTexts[TConflictGuardText.File_].Text;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Documents.ConflictGuard', cTexts);

end.
