/// <summary>Gemeinsame Typen und Hilfen von EnumTables und EnumTables.Repair: Namen auf oberster Ebene, Reparatur und
/// Elementnamen.</summary>
/// <remarks>
/// Gemeinsames von Atlas.Common.Pascal.EnumTables und Atlas.Common.Pascal.EnumTables.Repair (#667): die auf
/// oberster Ebene deklarierten Namen, gegen die neue Tabellen und resourcestrings geprüft werden, die Typen
/// der Reparatur samt Titel und die Namen und Texte der Elemente (TEnumTableNames, #3901). Bindet weder die
/// Fassade noch Repair ein.</remarks>
unit Atlas.Common.Pascal.EnumTables.Shared;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Art des Elementtyps einer Tabelle, für den Wert neuer Einträge.</summary>
  TEnumTableElement = (Text, Number, Float, Boolean_, Char_, Pointer_, Enum, ResourceString_, Other);

  /// <summary>Wie neue Einträge aussehen.</summary>
  TEnumTableValues = record
    Element: TEnumTableElement;
    /// <summary>Elementtyp wie im Quelltext (für Low(TTyp)).</summary>
    ElementType: string;
    /// <summary>Indextyp, für die Namen neuer resourcestrings.</summary>
    IndexType: string;
    /// <summary>Werte neuer Einträge: Art AElement, Elementtyp AElementType und Indextyp AIndexType wie im
    /// Quelltext.</summary>
    class function Create(AElement: TEnumTableElement; const AElementType, AIndexType: string): TEnumTableValues;
      static;
  end;

  TEnumTableRepair = record
    Edits: TArray<TTextEdit>;
    /// <summary>Ergänzte Elemente.</summary>
    Added: TArray<string>;
    /// <summary>Entfernte Einträge wie im Quelltext.</summary>
    Removed: TArray<string>;
    /// <summary>Die Stelle ist geschätzt: Einträge ohne Hinweis auf ihr Element.</summary>
    Uncertain: Boolean;
    /// <summary>Indextyp der Tabelle für den Titel.</summary>
    IndexType: string;
    /// <summary>Titel der Code-Aktion.</summary>
    function Title: string;
  end;

  /// <summary>Namen, Texte und Titel der Elemente; TEnumTables leitet dorthin weiter.</summary>
  TEnumTableNames = class
  public
    /// <summary>Titel "Fehlenden Eintrag ergänzen (%s)" in der Sprache der Oberfläche; %s = Element.</summary>
    class function AddTitle: string; static;
    /// <summary>Titel "Fehlende Einträge ergänzen (%s)" in der Sprache der Oberfläche; %s = Elemente.</summary>
    class function AddManyTitle: string; static;
    /// <summary>Titel "Überzähligen Eintrag entfernen (%s)" in der Sprache der Oberfläche; %s = Eintrag.</summary>
    class function RemoveTitle: string; static;
    /// <summary>Titel "Überzählige Einträge entfernen (%d)" in der Sprache der Oberfläche; %d = Zahl.</summary>
    class function RemoveManyTitle: string; static;
    /// <summary>Titel "Tabelle an %s anpassen" in der Sprache der Oberfläche; %s = Typ.</summary>
    class function AdjustTitle: string; static;
    /// <summary>Zusatz ", Stelle geschätzt" für Titel, deren Stelle nicht sicher ist; in der Sprache der
    /// Oberfläche.</summary>
    class function UncertainSuffix: string; static;
    /// <summary>Gemeinsames Präfix aus Kleinbuchstaben aller Namen (os bei osNew, osPaid); '' ohne.</summary>
    class function CommonPrefix(const ANames: TArray<string>): string; static;
    /// <summary>Text eines Elements: APrefix weg, CamelCase getrennt: osPaymentDue → Payment due.</summary>
    class function DisplayText(const AName, APrefix: string): string; static;
    /// <summary>Vorgeschlagener Name der Tabelle: C + Typname ohne T + Names.</summary>
    class function TableName(const ATypeName: string): string; static;
    /// <summary>Name des resourcestring je Element: S + Typname ohne T + Element ohne Präfix.</summary>
    class function ResourceName(const ATypeName, AName, APrefix: string): string; static;
  end;

/// <summary>Auf oberster Ebene der Datei deklarierte Namen.</summary>
function DeclaredNames(ATree: TSyntaxTree): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Titel in beiden Sprachen (#1458).</summary>
  TEnumTableNamesText = (AddMissingEntry, AddMissingEntries, RemoveSurplusEntry, RemoveSurplusEntries, AdjustTableTo,
    PositionEstimated);

const
  cTexts: array[TEnumTableNamesText] of TAtlasText = (
    (De: 'Fehlenden Eintrag ergänzen (%s)'; En: 'Add missing entry (%s)'),
    (De: 'Fehlende Einträge ergänzen (%s)'; En: 'Add missing entries (%s)'),
    (De: 'Überzähligen Eintrag entfernen (%s)'; En: 'Remove surplus entry (%s)'),
    (De: 'Überzählige Einträge entfernen (%d)'; En: 'Remove surplus entries (%d)'),
    (De: 'Tabelle an %s anpassen'; En: 'Adjust table to %s'),
    (De: ', Stelle geschätzt'; En: ', position estimated'));

{$SCOPEDENUMS OFF}

{ TEnumTableNames }

class function TEnumTableNames.AddTitle: string;
begin
  Result := cTexts[TEnumTableNamesText.AddMissingEntry].Text;
end;

class function TEnumTableNames.AddManyTitle: string;
begin
  Result := cTexts[TEnumTableNamesText.AddMissingEntries].Text;
end;

class function TEnumTableNames.RemoveTitle: string;
begin
  Result := cTexts[TEnumTableNamesText.RemoveSurplusEntry].Text;
end;

class function TEnumTableNames.RemoveManyTitle: string;
begin
  Result := cTexts[TEnumTableNamesText.RemoveSurplusEntries].Text;
end;

class function TEnumTableNames.AdjustTitle: string;
begin
  Result := cTexts[TEnumTableNamesText.AdjustTableTo].Text;
end;

class function TEnumTableNames.UncertainSuffix: string;
begin
  Result := cTexts[TEnumTableNamesText.PositionEstimated].Text;
end;

function Bare(const ATypeName: string): string;
begin
  Result := ATypeName;
  if (Length(Result) > 1) and (Result[1] = 'T') and Result[2].IsUpper then
  begin
    Delete(Result, 1, 1);
  end;
end;

{ TEnumTableValues }

class function TEnumTableValues.Create(AElement: TEnumTableElement; const AElementType,
  AIndexType: string): TEnumTableValues;
begin
  Result.Element := AElement;
  Result.ElementType := AElementType;
  Result.IndexType := AIndexType;
end;

{ TEnumTableRepair }

function TEnumTableRepair.Title: string;
begin
  if (Added <> nil) and (Removed <> nil) then
  begin
    Result := Format(TEnumTableNames.AdjustTitle, [IndexType]);
  end
  else if Length(Added) = 1 then
  begin
    Result := Format(TEnumTableNames.AddTitle, [Added[0]]);
  end
  else if Added <> nil then
  begin
    Result := Format(TEnumTableNames.AddManyTitle, [string.Join(', ', Added)]);
  end
  else if Length(Removed) = 1 then
  begin
    Result := Format(TEnumTableNames.RemoveTitle, [Removed[0]]);
  end
  else
  begin
    Result := Format(TEnumTableNames.RemoveManyTitle, [Length(Removed)]);
  end;
  if Uncertain then
  begin
    Result := Result + TEnumTableNames.UncertainSuffix;
  end;
end;

{ TEnumTableNames }

class function TEnumTableNames.CommonPrefix(const ANames: TArray<string>): string;
var
  mName: string;
  mLength_, mIndex: Integer;
begin
  Result := '';
  if ANames = nil then
  begin
    Exit;
  end;
  // Kleinbuchstaben am Anfang des ersten Namens, dann kürzen, bis alle passen.
  mLength_ := 0;
  while (mLength_ < Length(ANames[0])) and ANames[0][mLength_ + 1].IsLower do
  begin
    Inc(mLength_);
  end;
  for mName in ANames do
  begin
    mIndex := 0;
    while (mIndex < mLength_) and (mIndex < Length(mName)) and (mName[mIndex + 1] = ANames[0][mIndex + 1]) do
    begin
      Inc(mIndex);
    end;
    mLength_ := mIndex;
  end;
  // Nach dem Präfix muss in jedem Namen noch etwas Großes folgen (osNew, nicht open/other).
  for mName in ANames do
  begin
    if (Length(mName) <= mLength_) or not (mName[mLength_ + 1].IsUpper or mName[mLength_ + 1].IsDigit) then
    begin
      Exit;
    end;
  end;
  Result := Copy(ANames[0], 1, mLength_);
end;

/// <summary>Großbuchstabe an AAt nach Großbuchstaben, vor einem Kleinbuchstaben (HTTPError: E).</summary>
function IsAcronymEnd(const AText: string; AAt: Integer): Boolean;
begin
  Result := AText[AAt - 1].IsUpper and (AAt < Length(AText)) and AText[AAt + 1].IsLower;
end;

/// <summary>Wortgrenze vor AAt: klein → groß, oder groß → groß+klein (HTTPError → HTTP Error).</summary>
function IsWordBreak(const AText: string; AAt: Integer): Boolean;
begin
  Result := AText[AAt].IsUpper and (AText[AAt - 1].IsLower or AText[AAt - 1].IsDigit or IsAcronymEnd(AText, AAt));
end;

/// <summary>AText an Leerzeichen und CamelCase-Grenzen getrennt (Teile können Leerzeichen enthalten).</summary>
function CamelWords(const AText: string): TArray<string>;
var
  mIndex, mStart: Integer;
begin
  Result := nil;
  mStart := 1;
  for mIndex := 2 to Length(AText) do
  begin
    if (AText[mIndex] <> ' ') and (AText[mIndex - 1] <> ' ') and IsWordBreak(AText, mIndex) then
    begin
      Result := Result + [Copy(AText, mStart, mIndex - mStart)];
      mStart := mIndex;
    end;
  end;
  Result := Result + [Copy(AText, mStart, MaxInt)];
end;

/// <summary>Abkürzungen (HTTP) bleiben groß, sonst nur das erste Wort mit großem Anfang.</summary>
function WordCase(const AWord: string; AFirst: Boolean): string;
begin
  Result := AWord;
  if (Length(AWord) > 1) and (UpperCase(AWord) = AWord) then
  begin
    Exit;
  end;
  if AFirst then
  begin
    Result := UpperCase(Copy(AWord, 1, 1)) + LowerCase(Copy(AWord, 2, MaxInt));
  end
  else
  begin
    Result := LowerCase(AWord);
  end;
end;

class function TEnumTableNames.DisplayText(const AName, APrefix: string): string;
var
  mRest, mWord, mText: string;
begin
  mRest := AName;
  if (APrefix <> '') and StartsStr(APrefix, mRest) then
  begin
    Delete(mRest, 1, Length(APrefix));
  end;
  Result := '';
  for mWord in CamelWords(StringReplace(mRest, '_', ' ', [rfReplaceAll])) do
  begin
    mText := Trim(mWord);
    if mText = '' then
    begin
      Continue;
    end;
    if Result <> '' then
    begin
      Result := Result + ' ';
    end;
    Result := Result + WordCase(mText, Result = '');
  end;
end;

class function TEnumTableNames.TableName(const ATypeName: string): string;
begin
  Result := 'C' + Bare(ATypeName) + 'Names';
end;

class function TEnumTableNames.ResourceName(const ATypeName, AName, APrefix: string): string;
var
  mRest: string;
begin
  mRest := AName;
  if (APrefix <> '') and StartsStr(APrefix, mRest) then
  begin
    Delete(mRest, 1, Length(APrefix));
  end;
  Result := 'S' + Bare(ATypeName) + UpperCase(Copy(mRest, 1, 1)) + Copy(mRest, 2, MaxInt);
end;

function DeclaredNames(ATree: TSyntaxTree): TArray<string>;
var
  mNames: TArray<string>;
begin
  mNames := nil;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if ANode.Kind in [TSyntaxKind.TypeDecl, TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl] then
      begin
        mNames := mNames + [ANode.Name];
      end;
      Result := not (ANode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.TypeDecl]);
    end);
  Result := mNames;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Pascal.EnumTables.Shared', cTexts);

end.
