/// <summary>Ergebnis von „Kann auslösen“: je Exception-Klasse der kürzeste Weg und die Grenzen der Suche.</summary>
/// <remarks>
/// Ergebnis von „Kann auslösen“ (#2598): je Exception-Klasse eine Zeile mit dem kürzesten Weg vom Ziel bis zur
/// auslösenden Stelle bzw. der Fundstelle des raise, dazu offen ausgewiesene Grenzen (nicht verfolgte virtuelle
/// Aufrufe und Methodenzeiger, Knoten- oder Zeitgrenze erreicht). Gesammelt wird in
/// Atlas.Common.Semantics.RaiseAnalysis; hier stehen nur die Daten und ihre Darstellung im Hover (Markdown und
/// atlas.raises).</remarks>
unit Atlas.Common.Semantics.RaisedExceptions;

interface

uses
  System.JSON;

type
{$SCOPEDENUMS ON}
  /// <summary>Woher die Klasse bekannt ist.</summary>
  TRaiseOrigin = (
    /// <summary>raise EFoo.Create… im Rumpf.</summary>
    Statement,
    /// <summary>&lt;exception cref&gt; der XMLDoc.</summary>
    XmlDoc,
    /// <summary>Bekannte Routine der RTL ohne XMLDoc (TKnownRaises).</summary>
    Library_);
{$SCOPEDENUMS OFF}

  TRaisedException = record
    ClassName: string;
    Origin: TRaiseOrigin;
    /// <summary>Aufgerufene Routinen vom Ziel aus bis zur auslösenden, ohne das Ziel; leer, wenn das Ziel selbst
    /// auslöst.</summary>
    Path: TArray<string>;
    /// <summary>Fundstelle: das raise, bei XmlDoc und Library_ der Aufruf in der letzten verfolgten Routine; Line
    /// ab 0, -1 ohne.</summary>
    FileName: string;
    Line: Integer;
    /// <summary>Unit der Klasse bei Library_ ('' sonst).</summary>
    UnitName: string;
  end;

  TRaisedExceptions = record
  public const
    /// <summary>Höchstzahl der Zeilen im Markdown; der Rest steht als „und N weitere“.</summary>
    cMarkdownLines = 12;
  public
    /// <summary>Name des Ziels für den Pfad („← Load“).</summary>
    Target: string;
    /// <summary>Verfolgte Aufrufebenen.</summary>
    Depth: Integer;
    Items: TArray<TRaisedException>;
    /// <summary>Nicht verfolgte Aufrufe über virtual/Interface bzw. Methodenzeiger.</summary>
    Virtuals: Integer;
    Pointers: Integer;
    /// <summary>Knoten- oder Zeitgrenze erreicht: Es kann mehr geben.</summary>
    Truncated: Boolean;
    /// <summary>Keine Exception gefunden und die Suche vollständig?</summary>
    function IsEmpty: Boolean;
    /// <summary>Wurde alles verfolgt (keine offenen virtuellen Aufrufe oder Methodenzeiger, keine Grenze
    /// erreicht)?</summary>
    function IsComplete: Boolean;
    /// <summary>Weg zur Anzeige: „TFileStream.Create ← ReadText ← Load“; '' ohne Weg.</summary>
    function PathText(const AItem: TRaisedException): string;
    /// <summary>Abschnitt „Can raise“; '' ohne Fund und ohne Grenzen.</summary>
    function ToMarkdown: string;
    /// <summary>atlas.raises; nil wie bei ToMarkdown. Der Aufrufer übernimmt das Objekt.</summary>
    function ToJson: TJSONObject;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

type
{$SCOPEDENUMS ON}
  TRaisedText = (Heading, Library_, Incomplete, Virtuals, Pointers, Limit, More);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TRaisedText] of TAtlasText = (
    (De: 'Kann auslösen (bis Tiefe %d)'; En: 'Can raise (up to depth %d)'),
    (De: 'RTL'; En: 'RTL'),
    (De: 'unvollständig'; En: 'incomplete'),
    (De: '%d virtuelle Aufrufe nicht verfolgt'; En: '%d virtual calls not followed'),
    (De: '%d Methodenzeiger nicht verfolgt'; En: '%d method pointers not followed'),
    (De: 'Grenze erreicht'; En: 'limit reached'),
    (De: 'und %d weitere'; En: 'and %d more'));

  cOrigins: array[TRaiseOrigin] of string = ('raise', 'xmlDoc', 'library');

{ TRaisedExceptions }

function TRaisedExceptions.IsEmpty: Boolean;
begin
  Result := (Length(Items) = 0) and IsComplete;
end;

function TRaisedExceptions.IsComplete: Boolean;
begin
  Result := (Virtuals = 0) and (Pointers = 0) and not Truncated;
end;

function TRaisedExceptions.PathText(const AItem: TRaisedException): string;
var
  mIndex: Integer;
begin
  Result := '';
  if Length(AItem.Path) = 0 then
  begin
    Exit;
  end;
  for mIndex := High(AItem.Path) downto 0 do
  begin
    Result := Result + AItem.Path[mIndex] + ' ← ';
  end;
  Result := Result + Target;
end;

/// <summary>Fundstelle als „Datei.pas:412“ (Zeile ab 1); '' ohne.</summary>
function PlaceText(const AItem: TRaisedException): string;
begin
  Result := '';
  if (AItem.FileName <> '') and (AItem.Line >= 0) then
  begin
    Result := ExtractFileName(AItem.FileName) + ':' + IntToStr(AItem.Line + 1);
  end;
end;

/// <summary>Zeile hinter der Klasse: Weg, sonst Fundstelle; bei der RTL der Hinweis dahinter.</summary>
function DetailText(const ARaises: TRaisedExceptions; const AItem: TRaisedException): string;
begin
  Result := ARaises.PathText(AItem);
  if Result = '' then
  begin
    Result := PlaceText(AItem);
  end;
  if AItem.Origin = TRaiseOrigin.Library_ then
  begin
    Result := Trim(Result + ' (' + cTexts[TRaisedText.Library_].Text + ')');
  end;
end;

/// <summary>„unvollständig: 2 virtuelle Aufrufe nicht verfolgt, Grenze erreicht“; '' wenn vollständig.</summary>
function LimitsText(const ARaises: TRaisedExceptions): string;
var
  mParts: TArray<string>;
begin
  Result := '';
  if ARaises.IsComplete then
  begin
    Exit;
  end;
  mParts := nil;
  if ARaises.Virtuals > 0 then
  begin
    mParts := mParts + [cTexts[TRaisedText.Virtuals].Fmt([ARaises.Virtuals])];
  end;
  if ARaises.Pointers > 0 then
  begin
    mParts := mParts + [cTexts[TRaisedText.Pointers].Fmt([ARaises.Pointers])];
  end;
  if ARaises.Truncated then
  begin
    mParts := mParts + [cTexts[TRaisedText.Limit].Text];
  end;
  Result := cTexts[TRaisedText.Incomplete].Text + ': ' + string.Join(', ', mParts);
end;

function TRaisedExceptions.ToMarkdown: string;
var
  mIndex: Integer;
  mDetail, mLimits: string;
begin
  Result := '';
  if IsEmpty then
  begin
    Exit;
  end;
  Result := '**' + cTexts[TRaisedText.Heading].Fmt([Depth]) + '**';
  for mIndex := 0 to Length(Items) - 1 do
  begin
    if mIndex = cMarkdownLines then
    begin
      Result := Result + #10 + '- ' + cTexts[TRaisedText.More].Fmt([Length(Items) - cMarkdownLines]);
      Break;
    end;
    Result := Result + #10 + '- `' + Items[mIndex].ClassName + '`';
    mDetail := DetailText(Self, Items[mIndex]);
    if mDetail <> '' then
    begin
      Result := Result + ' · ' + mDetail;
    end;
  end;
  mLimits := LimitsText(Self);
  if mLimits <> '' then
  begin
    Result := Result + #10#10 + '*' + mLimits + '*';
  end;
end;

function ItemJson(const AItem: TRaisedException): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('class', AItem.ClassName);
  Result.AddPair('origin', cOrigins[AItem.Origin]);
  if Length(AItem.Path) > 0 then
  begin
    Result.AddPair('path', TJsonBuild.Strings(AItem.Path));
  end;
  TJsonBuild.AddText(Result, 'file', AItem.FileName);
  if (AItem.FileName <> '') and (AItem.Line >= 0) then
  begin
    Result.AddPair('line', TJSONNumber.Create(AItem.Line));
  end;
  TJsonBuild.AddText(Result, 'unit', AItem.UnitName);
end;

function TRaisedExceptions.ToJson: TJSONObject;
var
  mItems: TJSONArray;
  mItem: TRaisedException;
begin
  Result := nil;
  if IsEmpty then
  begin
    Exit;
  end;
  Result := TJSONObject.Create;
  Result.AddPair('depth', TJSONNumber.Create(Depth));
  mItems := TJSONArray.Create;
  for mItem in Items do
  begin
    mItems.AddElement(ItemJson(mItem));
  end;
  Result.AddPair('items', mItems);
  if Virtuals > 0 then
  begin
    Result.AddPair('virtualCalls', TJSONNumber.Create(Virtuals));
  end;
  if Pointers > 0 then
  begin
    Result.AddPair('methodPointers', TJSONNumber.Create(Pointers));
  end;
  TJsonBuild.AddFlag(Result, 'truncated', Truncated);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Semantics.RaisedExceptions', cTexts);

end.
