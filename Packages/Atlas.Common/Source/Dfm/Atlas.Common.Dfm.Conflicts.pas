/// <summary>Merge-Konflikte in Formulardateien objektweise (#1892): Zuordnung der Konfliktblöcke zu Objekten und
/// Prüfung, ob die Datei nach einer Wahl lesbar ist.</summary>
/// <remarks>
/// Merge-Konflikte in Formulardateien, objektweise (#1892): zu welchem Objekt ein Konfliktblock gehört,
/// welche Objekte er deklariert und ob die Formulardatei nach einer Wahl wieder lesbar ist (dann kann der
/// Designer sie öffnen).</remarks>
unit Atlas.Common.Dfm.Conflicts;

interface

uses
  Atlas.Text.ConflictMarkers.Contract;

type
  TDfmConflicts = class
  public
    /// <summary>Pfad der Objekte um ABlock in AText (Form1.Panel1); Sammlungseinträge (item) zählen nicht,
    /// vorangehende Blöcke mit ihrer eigenen Fassung. '' außerhalb jedes Objekts.</summary>
    class function OwnerPath(const AText: string; const ABlock: TConflictBlock): string; static;
    /// <summary>Namen der Objekte, die eine Seite von ABlock deklariert (eigene, dann andere), ohne Doppelte.</summary>
    class function DeclaredObjects(const ABlock: TConflictBlock): TArray<string>; static;
    /// <summary>Liest sich AText nach Auflösen aller Blöcke mit AChoice fehlerfrei als Formulardatei?</summary>
    class function ParsesAfter(const AText: string; AChoice: TConflictChoice): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Text.ConflictMarkers,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.Parser;

/// <summary>Name aus einer Kopfzeile "object|inherited|inline Name: TTyp"; False bei anderen Zeilen.</summary>
function ObjectName(const ALine: string; out AName: string): Boolean;
var
  mLine, mWord: string;
  mSpace, mColon: Integer;
begin
  AName := '';
  mLine := Trim(ALine);
  mSpace := Pos(' ', mLine);
  mWord := LowerCase(Copy(mLine, 1, mSpace - 1));
  Result := (mSpace > 0) and ((mWord = 'object') or (mWord = 'inherited') or (mWord = 'inline'));
  if Result then
  begin
    AName := Trim(Copy(mLine, mSpace + 1, MaxInt));
    mColon := Pos(':', AName);
    if mColon > 0 then
    begin
      AName := Trim(Copy(AName, 1, mColon - 1));
    end;
  end;
end;

/// <summary>Schließt die Zeile ein Objekt oder einen Sammlungseintrag ("end", "end>")?</summary>
function IsEnd(const ALine: string): Boolean;
var
  mLine: string;
begin
  mLine := LowerCase(Trim(ALine));
  Result := (mLine = 'end') or (mLine = 'end>');
end;

/// <summary>Beginnt die Zeile einen Sammlungseintrag ("item", auch direkt hinter &lt;)?</summary>
function IsItem(const ALine: string): Boolean;
var
  mLine: string;
begin
  mLine := LowerCase(Trim(ALine));
  Result := (mLine = 'item') or (mLine = '<item');
end;

/// <summary>Objektpfad nach den Zeilen von AText; Sammlungseinträge als leere Einträge im Stapel.</summary>
function PathAfter(const AText: string): string;
var
  mStack: TList<string>;
  mLine, mName: string;
  mNames: TArray<string>;
begin
  mStack := TList<string>.Create;
  try
    for mLine in TTextLines.SplitLines(AText) do
    begin
      if ObjectName(mLine, mName) then
      begin
        mStack.Add(mName);
      end
      else if IsItem(mLine) then
      begin
        mStack.Add('');
      end
      else if IsEnd(mLine) and (mStack.Count > 0) then
      begin
        mStack.Delete(mStack.Count - 1);
      end;
    end;
    mNames := nil;
    for mName in mStack do
    begin
      if mName <> '' then
      begin
        mNames := mNames + [mName];
      end;
    end;
    Result := string.Join('.', mNames);
  finally
    mStack.Free;
  end;
end;

{ TDfmConflicts }

class function TDfmConflicts.OwnerPath(const AText: string; const ABlock: TConflictBlock): string;
var
  mLines: TArray<string>;
begin
  mLines := Copy(TTextLines.SplitKeepingBreaks(AText), 0, ABlock.StartLine);
  // Vorangehende Blöcke mit der eigenen Fassung, wie der Parser den Rest der Datei liest.
  Result := PathAfter(TConflictMarkers.ResolveAll(string.Join('', mLines), TConflictChoice.Mine));
end;

class function TDfmConflicts.DeclaredObjects(const ABlock: TConflictBlock): TArray<string>;
var
  mSeen: THashSet<string>;
  mLine, mName: string;
  mLines: TArray<string>;
begin
  Result := nil;
  mLines := ABlock.Mine + ABlock.Theirs;
  mSeen := THashSet<string>.Create;
  try
    for mLine in mLines do
    begin
      // Add meldet False, wenn der Name schon dabei war.
      if ObjectName(mLine, mName) and mSeen.Add(LowerCase(mName)) then
      begin
        Result := Result + [mName];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

class function TDfmConflicts.ParsesAfter(const AText: string; AChoice: TConflictChoice): Boolean;
var
  mDocument: TDfmDocument;
begin
  mDocument := TDfmParser.Parse(TConflictMarkers.ResolveAll(AText, AChoice));
  try
    Result := (Length(mDocument.Errors) = 0) and Assigned(mDocument.Root);
  finally
    mDocument.Free;
  end;
end;

end.
