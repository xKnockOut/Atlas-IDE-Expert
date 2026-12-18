/// <summary>Treffer in Formulardateien: Komponente und Eigenschaft zu einer Zeile einer Text-DFM bzw. -FMX.</summary>
/// <remarks>
/// Treffer in Formulardateien (#2291), ohne VCL: Zu einer Zeile einer Text-DFM bzw. -FMX die Komponente und die
/// Eigenschaft, in deren Block sie steht. Gelesen wird Zeile für Zeile bis zum Treffer:
/// - object, inherited und inline eröffnen eine Komponente (Name vor dem Doppelpunkt; „object TFoo“ ohne Namen zählt
///   nicht als Glied), end schließt sie.
/// - „Name = Wert“ ist eine Eigenschaft. Mehrzeilige Werte gehören zur Eigenschaft, die sie eröffnet: Liste „(“ bis
///   „)“, Binärdaten „{“ bis „}“, Text, der mit „+“ weitergeht oder erst in der nächsten Zeile beginnt.
/// - Sammlungen „Name = &lt;“ mit item … end bis „end&gt;“: Eigenschaften darin heißen Name[Index].Eigenschaft (ab 0).
/// - Zeichen in Anführungszeichen zählen für Klammern und „+“ nicht mit ('' ist ein Anführungszeichen im Text).
/// Binäre Formulardateien kommen hier nicht an: Die Suche über Dateien liest nur Text.</remarks>
unit Atlas.IDE.Search.Find.FormPlaces;

interface

uses
  Atlas.IDE.Search.Find.Contract.FormPlaces;

type
  TAtlasFormPlaces = class
  public
    /// <summary>Ist AFileName eine Formulardatei (.dfm oder .fmx)?</summary>
    class function IsFormFile(const AFileName: string): Boolean; static;
    /// <summary>Ort der Zeile ALine (ab 1) in ALines.</summary>
    class function PlaceAt(const ALines: TArray<string>; ALine: Integer): TAtlasFormPlace; static;
    /// <summary>Zeile der Trefferliste: „btnSpeichern · Font.Name = 'Tahoma'“.</summary>
    class function HitText(const APlace: TAtlasFormPlace; const ALineText: string): string; static;
  end;

  /// <summary>IAtlasFormPlaces über die Klassenmethoden von TAtlasFormPlaces (für das Hosting).</summary>
  TAtlasFormPlacesService = class(TInterfacedObject, IAtlasFormPlaces)
  public
    /// <inheritdoc/>
    function IsFormFile(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function PlaceAt(const ALines: TArray<string>; ALine: Integer): TAtlasFormPlace;
    /// <inheritdoc/>
    function HitText(const APlace: TAtlasFormPlace; const ALineText: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

type
{$SCOPEDENUMS ON}
  TBlockKind = (Component, Collection, Item);
  /// <summary>Mehrzeiliger Wert: Liste, Binärdaten, fortgesetzter Text.</summary>
  TOpenValue = (None, List, Binary, Continued);
{$SCOPEDENUMS OFF}

  TBlock = record
    Kind: TBlockKind;
    /// <summary>Komponente: ihr Name; Sammlung: Pfad der Eigenschaft.</summary>
    Name: string;
    /// <summary>Sammlung: Index des letzten Eintrags (-1 vor dem ersten).</summary>
    Items: Integer;
  end;

  /// <summary>Zustand beim Lesen bis zur Trefferzeile.</summary>
  TReader = record
    Blocks: TArray<TBlock>;
    Open: TOpenValue;
    OpenProperty: string;
    procedure Push(AKind: TBlockKind; const AName: string);
    procedure Pop;
    function Top: Integer;
    function FormName: string;
    function ComponentPath: string;
    /// <summary>Vorsatz für Eigenschaften im aktuellen Eintrag einer Sammlung (Columns[1].); sonst leer.</summary>
    function ItemPrefix: string;
    /// <summary>Eigenschaft der Sammlung, in deren Eintrag die Zeile steht; sonst leer.</summary>
    function ItemPath: string;
    procedure ReadProperty(const AText: string; out AName: string);
    procedure ReadOpenLine(const AText: string);
    function Place(const AProperty: string): TAtlasFormPlace;
    /// <summary>Zeile mit Schlüsselwort (object, inherited, inline, end, item); False ohne.</summary>
    function ReadKeyword(const AText: string; AWant: Boolean; out APlace: TAtlasFormPlace): Boolean;
    /// <summary>Nächste Zeile lesen; mit AWant ihr Ort (vor dem Schließen eines Blocks).</summary>
    function ReadLine(const AText: string; AWant: Boolean): TAtlasFormPlace;
  end;

/// <summary>AText ohne Zeichen in Anführungszeichen (für Klammern und „+“).</summary>
function Unquoted(const AText: string): string;
var
  mIndex: Integer;
  mQuoted: Boolean;
begin
  Result := '';
  mQuoted := False;
  for mIndex := 1 to Length(AText) do
  begin
    if AText[mIndex] = '''' then
    begin
      mQuoted := not mQuoted;
    end
    else if not mQuoted then
    begin
      Result := Result + AText[mIndex];
    end;
  end;
  Result := Trim(Result);
end;

function EndsWith(const AText: string; AChar: Char): Boolean;
begin
  Result := (AText <> '') and (AText[Length(AText)] = AChar);
end;

/// <summary>Erstes Wort von AText, klein.</summary>
function FirstWord(const AText: string): string;
var
  mEnd: Integer;
begin
  mEnd := 1;
  while (mEnd <= Length(AText)) and CharInSet(AText[mEnd], ['A'..'Z', 'a'..'z', '_', '0'..'9']) do
  begin
    Inc(mEnd);
  end;
  Result := LowerCase(Copy(AText, 1, mEnd - 1));
end;

/// <summary>Name aus „object Name: TKlasse [2]“; leer ohne Doppelpunkt.</summary>
function ObjectName(const AText, AKeyword: string): string;
var
  mRest: string;
  mColon: Integer;
begin
  mRest := Trim(Copy(AText, Length(AKeyword) + 1, MaxInt));
  mColon := Pos(':', mRest);
  Result := '';
  if mColon > 0 then
  begin
    Result := Trim(Copy(mRest, 1, mColon - 1));
  end;
end;

{ TReader }

procedure TReader.Push(AKind: TBlockKind; const AName: string);
var
  mBlock: TBlock;
begin
  mBlock.Kind := AKind;
  mBlock.Name := AName;
  mBlock.Items := -1;
  SetLength(Blocks, Length(Blocks) + 1);
  Blocks[High(Blocks)] := mBlock;
end;

procedure TReader.Pop;
begin
  if Length(Blocks) > 0 then
  begin
    SetLength(Blocks, Length(Blocks) - 1);
  end;
end;

function TReader.Top: Integer;
begin
  Result := High(Blocks);
end;

function TReader.FormName: string;
begin
  Result := '';
  if (Length(Blocks) > 0) and (Blocks[0].Kind = TBlockKind.Component) then
  begin
    Result := Blocks[0].Name;
  end;
end;

function TReader.ComponentPath: string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 1 to High(Blocks) do
  begin
    if (Blocks[mIndex].Kind = TBlockKind.Component) and (Blocks[mIndex].Name <> '') then
    begin
      if Result <> '' then
      begin
        Result := Result + '.';
      end;
      Result := Result + Blocks[mIndex].Name;
    end;
  end;
end;

function TReader.ItemPath: string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := High(Blocks) downto 1 do
  begin
    if Blocks[mIndex].Kind = TBlockKind.Component then
    begin
      Exit;
    end;
    if (Blocks[mIndex].Kind = TBlockKind.Item) and (Blocks[mIndex - 1].Kind = TBlockKind.Collection) then
    begin
      Exit(Blocks[mIndex - 1].Name + '[' + IntToStr(Blocks[mIndex - 1].Items) + ']');
    end;
  end;
end;

function TReader.ItemPrefix: string;
begin
  Result := ItemPath;
  if Result <> '' then
  begin
    Result := Result + '.';
  end;
end;

procedure TReader.ReadProperty(const AText: string; out AName: string);
var
  mEquals: Integer;
  mValue, mBare: string;
begin
  mEquals := Pos('=', AText);
  AName := ItemPrefix + Trim(Copy(AText, 1, mEquals - 1));
  mValue := Trim(Copy(AText, mEquals + 1, MaxInt));
  mBare := Unquoted(mValue);
  Open := TOpenValue.None;
  if mValue = '' then
  begin
    Open := TOpenValue.Continued;
  end
  else if mValue[1] = '(' then
  begin
    if not EndsWith(mBare, ')') then
    begin
      Open := TOpenValue.List;
    end;
  end
  else if mValue[1] = '{' then
  begin
    if not EndsWith(mBare, '}') then
    begin
      Open := TOpenValue.Binary;
    end;
  end
  else if mValue[1] = '<' then
  begin
    if not EndsWith(mBare, '>') then
    begin
      Push(TBlockKind.Collection, AName);
    end;
  end
  else if EndsWith(mBare, '+') then
  begin
    Open := TOpenValue.Continued;
  end;
  OpenProperty := AName;
end;

procedure TReader.ReadOpenLine(const AText: string);
var
  mBare: string;
begin
  mBare := Unquoted(AText);
  case Open of
    TOpenValue.List:
      if EndsWith(mBare, ')') then
      begin
        Open := TOpenValue.None;
      end;
    TOpenValue.Binary:
      if EndsWith(mBare, '}') then
      begin
        Open := TOpenValue.None;
      end;
    TOpenValue.Continued:
      if not EndsWith(mBare, '+') then
      begin
        Open := TOpenValue.None;
      end;
    TOpenValue.None:
      begin
        // Kein offener Wert: ReadLine ruft hier nicht.
      end;
  end;
end;

function TReader.Place(const AProperty: string): TAtlasFormPlace;
begin
  Result := Default(TAtlasFormPlace);
  Result.Found := Length(Blocks) > 0;
  Result.FormName := FormName;
  Result.ComponentPath := ComponentPath;
  Result.PropertyPath := AProperty;
end;

function TReader.ReadKeyword(const AText: string; AWant: Boolean; out APlace: TAtlasFormPlace): Boolean;
const
  cEnd = 3;
  cItem = 4;
var
  mWord: string;
begin
  APlace := Default(TAtlasFormPlace);
  mWord := FirstWord(AText);
  Result := True;
  case IndexStr(mWord, ['object', 'inherited', 'inline', 'end', 'item']) of
    0, 1, 2:
      begin
        Push(TBlockKind.Component, ObjectName(AText, mWord));
        if AWant then
        begin
          APlace := Place('');
        end;
      end;
    cEnd:
      begin
        if AWant then
        begin
          APlace := Place(ItemPath);
        end;
        Pop;
        // „end>“ schließt mit dem Eintrag auch die Sammlung.
        if (AText <> 'end') and EndsWith(AText, '>') and (Top >= 0) and (Blocks[Top].Kind = TBlockKind.Collection) then
        begin
          Pop;
        end;
      end;
    cItem:
      Result := (Top >= 0) and (Blocks[Top].Kind = TBlockKind.Collection);
  else
    Result := False;
  end;
  if Result and (mWord = 'item') then
  begin
    Inc(Blocks[Top].Items);
    Push(TBlockKind.Item, '');
    if AWant then
    begin
      APlace := Place(ItemPath);
    end;
  end;
end;

function TReader.ReadLine(const AText: string; AWant: Boolean): TAtlasFormPlace;
var
  mName: string;
begin
  Result := Default(TAtlasFormPlace);
  if Open <> TOpenValue.None then
  begin
    if AWant then
    begin
      Result := Place(OpenProperty);
    end;
    ReadOpenLine(AText);
  end
  else if not ReadKeyword(AText, AWant, Result) then
  begin
    mName := ItemPath;
    if Pos('=', AText) > 1 then
    begin
      ReadProperty(AText, mName);
    end;
    if AWant then
    begin
      Result := Place(mName);
    end;
  end;
end;

{ TAtlasFormPlaces }

class function TAtlasFormPlaces.IsFormFile(const AFileName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.dfm') or SameText(ExtractFileExt(AFileName), '.fmx');
end;

class function TAtlasFormPlaces.PlaceAt(const ALines: TArray<string>; ALine: Integer): TAtlasFormPlace;
var
  mReader: TReader;
  mIndex: Integer;
begin
  Result := Default(TAtlasFormPlace);
  if (ALine < 1) or (ALine > Length(ALines)) then
  begin
    Exit;
  end;
  mReader := Default(TReader);
  for mIndex := 0 to ALine - 1 do
  begin
    Result := mReader.ReadLine(Trim(ALines[mIndex]), mIndex = ALine - 1);
  end;
end;

class function TAtlasFormPlaces.HitText(const APlace: TAtlasFormPlace; const ALineText: string): string;
var
  mText, mLineProperty, mPath: string;
begin
  mText := Trim(ALineText);
  if not APlace.Found then
  begin
    Exit(mText);
  end;
  mPath := APlace.PropertyPath;
  mLineProperty := '';
  if Pos('=', mText) > 1 then
  begin
    mLineProperty := Trim(Copy(mText, 1, Pos('=', mText) - 1));
  end;
  Result := APlace.ComponentName + ' · ';
  if (mPath = '') or ((mLineProperty <> '') and SameText(mPath, mLineProperty)) then
  begin
    // Die Zeile nennt die Eigenschaft schon.
    Result := Result + mText;
  end
  else if (mLineProperty <> '') and SameText(Copy(mPath, Length(mPath) - Length(mLineProperty), MaxInt),
    '.' + mLineProperty) then
  begin
    // In einer Sammlung: Vorsatz davor (Columns[1].FieldName = 'Kunde').
    Result := Result + Copy(mPath, 1, Length(mPath) - Length(mLineProperty)) + mText;
  end
  else
  begin
    Result := Result + mPath + ': ' + mText;
  end;
end;

{ TAtlasFormPlacesService }

function TAtlasFormPlacesService.IsFormFile(const AFileName: string): Boolean;
begin
  Result := TAtlasFormPlaces.IsFormFile(AFileName);
end;

function TAtlasFormPlacesService.PlaceAt(const ALines: TArray<string>; ALine: Integer): TAtlasFormPlace;
begin
  Result := TAtlasFormPlaces.PlaceAt(ALines, ALine);
end;

function TAtlasFormPlacesService.HitText(const APlace: TAtlasFormPlace; const ALineText: string): string;
begin
  Result := TAtlasFormPlaces.HitText(APlace, ALineText);
end;

end.
