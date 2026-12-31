/// <summary>„Kann auslösen“ im Hover (#2598): Markdown und das Feld atlas.raises.</summary>
/// <remarks>Die Daten sammelt Atlas.Common.Semantics.RaiseAnalysis als TRaisedExceptions.</remarks>
unit Lsp.Internals.Hover.Raises;

interface

uses
  System.JSON,
  Atlas.Common.Semantics.RaisedExceptions;

type
  /// <summary>Darstellung von TRaisedExceptions im Hover.</summary>
  THoverRaises = class
  public const
    /// <summary>Höchstzahl der Zeilen im Markdown; der Rest steht als „und N weitere“.</summary>
    cMarkdownLines = 12;
  public
    /// <summary>Abschnitt „Can raise“ zu ARaises; '' ohne Fund und ohne Grenzen.</summary>
    class function ToMarkdown(const ARaises: TRaisedExceptions): string; static;
    /// <summary>atlas.raises zu ARaises; nil wie bei ToMarkdown. Der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const ARaises: TRaisedExceptions): TJSONObject; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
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

{ THoverRaises }

class function THoverRaises.ToMarkdown(const ARaises: TRaisedExceptions): string;
var
  mIndex: Integer;
  mDetail, mLimits: string;
begin
  Result := '';
  if ARaises.IsEmpty then
  begin
    Exit;
  end;
  Result := '**' + cTexts[TRaisedText.Heading].Fmt([ARaises.Depth]) + '**';
  for mIndex := 0 to Length(ARaises.Items) - 1 do
  begin
    if mIndex = cMarkdownLines then
    begin
      Result := Result + #10 + '- ' + cTexts[TRaisedText.More].Fmt([Length(ARaises.Items) - cMarkdownLines]);
      Break;
    end;
    Result := Result + #10 + '- `' + ARaises.Items[mIndex].ClassName + '`';
    mDetail := DetailText(ARaises, ARaises.Items[mIndex]);
    if mDetail <> '' then
    begin
      Result := Result + ' · ' + mDetail;
    end;
  end;
  mLimits := LimitsText(ARaises);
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

class function THoverRaises.ToJson(const ARaises: TRaisedExceptions): TJSONObject;
var
  mItems: TJSONArray;
  mItem: TRaisedException;
begin
  Result := nil;
  if ARaises.IsEmpty then
  begin
    Exit;
  end;
  Result := TJSONObject.Create;
  Result.AddPair('depth', TJSONNumber.Create(ARaises.Depth));
  mItems := TJSONArray.Create;
  for mItem in ARaises.Items do
  begin
    mItems.AddElement(ItemJson(mItem));
  end;
  Result.AddPair('items', mItems);
  if ARaises.Virtuals > 0 then
  begin
    Result.AddPair('virtualCalls', TJSONNumber.Create(ARaises.Virtuals));
  end;
  if ARaises.Pointers > 0 then
  begin
    Result.AddPair('methodPointers', TJSONNumber.Create(ARaises.Pointers));
  end;
  TJsonBuild.AddFlag(Result, 'truncated', ARaises.Truncated);
end;

initialization
  TAtlasTextTables.Add('Lsp.Internals.Hover.Raises', cTexts);

end.
