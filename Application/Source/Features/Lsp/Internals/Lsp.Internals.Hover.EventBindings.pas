/// <summary>Verdrahtete Handler im Hover über einer Ereignis-Eigenschaft (#2592): welche Methoden laut Formulardatei
/// und Quelltext dem Ereignis zugewiesen sind.</summary>
/// <remarks>
/// Verdrahtete Handler im Hover über einer Ereignis-Eigenschaft (#2592): Über FListView.OnSelectItem oder
/// FButton.OnClick nennt der Hover, welche Methoden laut Formulardatei (ListTests.OnSelectItem =
/// ListTestsSelectItem) und laut Code (FButton.OnClick := Clicked, auch := nil) daran hängen, jeweils mit
/// Fundstelle und dem Rumpf des Handlers.
///
/// Die Daten kommen aus derselben Erhebung wie der Befehl atlas.server.eventHandlers (#856,
/// TEventHandlers.Collect), hier für die Unit mit dem Hover und ihre Formulardateien. Mit einem Objekt vor dem
/// Punkt (FButton.OnClick) zählen nur dessen Belegungen; ohne Objekt (OnClick in der Klasse selbst) alle der Unit,
/// gekürzt auf cMaxItems.</remarks>
unit Lsp.Internals.Hover.EventBindings;

interface

uses
  System.JSON,
  Atlas.Common.Dfm.EventHandlers;

type
  /// <summary>Eine Belegung: Komponente → Handler, mit Fundstelle der Zuweisung und des Rumpfs.</summary>
  THoverEventBinding = record
    /// <summary>form oder code.</summary>
    Origin: string;
    Component: string;
    /// <summary>Name des Handlers; '' bei einer nil-Zuweisung (Cleared).</summary>
    Handler: string;
    Cleared: Boolean;
    /// <summary>Formulardatei bzw. Unit mit der Zuweisung, Zeile ab 0.</summary>
    SourceFile: string;
    SourceLine: Integer;
    /// <summary>Rumpf des Handlers (Zeile des begin ab 0); HandlerFile '' ohne Rumpf in der Unit.</summary>
    HandlerFile: string;
    HandlerLine: Integer;
  end;

  THoverEventBindings = record
  public const
    /// <summary>Höchstzahl der Belegungen ohne Objekt vor dem Punkt; der Rest zählt in Omitted.</summary>
    cMaxItems = 20;
  public
    /// <summary>OnClick …; '' wenn das Symbol keine Ereignis-Eigenschaft ist.</summary>
    Event: string;
    Items: TArray<THoverEventBinding>;
    Omitted: Integer;
    /// <summary>Kein Abschnitt (keine Ereignis-Eigenschaft); ohne Belegung steht der Hinweis „Kein Handler“.
    /// </summary>
    function IsEmpty: Boolean;
    /// <summary>Abschnitt als Markdown mit Handlern und Fundstellen; „Kein Handler“ ohne Belegung, '' bei
    /// IsEmpty.</summary>
    function ToMarkdown: string;
    /// <summary>Derselbe Abschnitt als Klartext; „Kein Handler“ ohne Belegung, '' bei IsEmpty.</summary>
    function ToPlainText: string;
    /// <summary>Für den Atlas-Tooltip (atlas.eventBindings); nil bei IsEmpty. Der Aufrufer übernimmt das Objekt.
    /// </summary>
    function ToJson: TJSONObject;
    /// <summary>Belegungen von AEvent aus AHandlers; AComponent '' = alle, sonst nur diese Komponente.</summary>
    class function Select(const AHandlers: TArray<TEventHandler>; const AEvent,
      AComponent: string): THoverEventBindings; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TEventBindingText = (Wired, NoHandler, Form, Code, Cleared, More);

const
  cTexts: array[TEventBindingText] of TAtlasText = (
    (De: 'Verdrahtet:'; En: 'Wired:'),
    (De: 'Kein Handler gefunden (Formulare und Code der Unit)'; En: 'No handler found (forms and code of the unit)'),
    (De: 'Formular'; En: 'Form'),
    (De: 'Code'; En: 'Code'),
    (De: 'wird gelöst in %s'; En: 'is cleared in %s'),
    (De: '+ %d weitere'; En: '+ %d more'));

{$SCOPEDENUMS OFF}

/// <summary>Datei:Zeile (Zeile ab 1) zum Lesen.</summary>
function PlaceText(const AFileName: string; ALine: Integer): string;
begin
  Result := ExtractFileName(AFileName) + ':' + IntToStr(ALine + 1);
end;

/// <summary>Eine Zeile ohne Auszeichnung: "Formular  ListTests.OnSelectItem → ListTestsSelectItem  Datei:88".
/// </summary>
function ItemText(const AItem: THoverEventBinding; const AEvent: string): string;
var
  mOrigin, mTarget: string;
begin
  if AItem.Origin = 'form' then
  begin
    mOrigin := cTexts[TEventBindingText.Form].Text;
  end
  else
  begin
    mOrigin := cTexts[TEventBindingText.Code].Text;
  end;
  mTarget := AEvent;
  if AItem.Component <> '' then
  begin
    mTarget := AItem.Component + '.' + AEvent;
  end;
  if AItem.Cleared then
  begin
    Result := mOrigin + '  ' + mTarget + ' := nil · ' +
      cTexts[TEventBindingText.Cleared].Fmt([PlaceText(AItem.SourceFile, AItem.SourceLine)]);
  end
  else
  begin
    Result := mOrigin + '  ' + mTarget + ' → ' + AItem.Handler + '  ' + PlaceText(AItem.SourceFile, AItem.SourceLine);
  end;
end;

function FromHandler(const AHandler: TEventHandler): THoverEventBinding;
begin
  Result := Default(THoverEventBinding);
  if AHandler.Origin = TEventHandlerOrigin.Form then
  begin
    Result.Origin := 'form';
  end
  else
  begin
    Result.Origin := 'code';
  end;
  Result.Component := AHandler.Component;
  Result.Handler := AHandler.Handler;
  Result.Cleared := AHandler.Cleared;
  Result.SourceFile := AHandler.SourceFile;
  Result.SourceLine := AHandler.SourceLine;
  Result.HandlerLine := -1;
  if AHandler.Line >= 0 then
  begin
    Result.HandlerFile := AHandler.FileName;
    Result.HandlerLine := AHandler.Line;
  end;
end;

{ THoverEventBindings }

function THoverEventBindings.IsEmpty: Boolean;
begin
  Result := Event = '';
end;

function THoverEventBindings.ToPlainText: string;
var
  mItem: THoverEventBinding;
begin
  Result := '';
  if IsEmpty then
  begin
    Exit;
  end;
  if Length(Items) = 0 then
  begin
    Exit(cTexts[TEventBindingText.NoHandler].Text);
  end;
  Result := cTexts[TEventBindingText.Wired].Text;
  for mItem in Items do
  begin
    Result := Result + #10 + '  ' + ItemText(mItem, Event);
  end;
  if Omitted > 0 then
  begin
    Result := Result + #10 + '  ' + cTexts[TEventBindingText.More].Fmt([Omitted]);
  end;
end;

function THoverEventBindings.ToMarkdown: string;
var
  mItem: THoverEventBinding;
begin
  Result := '';
  if IsEmpty then
  begin
    Exit;
  end;
  if Length(Items) = 0 then
  begin
    Exit('*' + cTexts[TEventBindingText.NoHandler].Text + '*');
  end;
  Result := '**' + cTexts[TEventBindingText.Wired].Text + '**';
  for mItem in Items do
  begin
    Result := Result + #10 + '- `' + ItemText(mItem, Event) + '`';
  end;
  if Omitted > 0 then
  begin
    Result := Result + #10 + '- ' + cTexts[TEventBindingText.More].Fmt([Omitted]);
  end;
end;

function THoverEventBindings.ToJson: TJSONObject;
var
  mItems: TJSONArray;
  mItem: THoverEventBinding;
  mJson: TJSONObject;
begin
  Result := nil;
  if IsEmpty then
  begin
    Exit;
  end;
  Result := TJSONObject.Create;
  Result.AddPair('event', Event);
  mItems := TJSONArray.Create;
  for mItem in Items do
  begin
    mJson := TJSONObject.Create;
    mJson.AddPair('origin', mItem.Origin);
    mJson.AddPair('component', mItem.Component);
    mJson.AddPair('handler', mItem.Handler);
    if mItem.Cleared then
    begin
      mJson.AddPair('cleared', TJSONBool.Create(True));
    end;
    mJson.AddPair('source', mItem.SourceFile);
    mJson.AddPair('sourceLine', TJSONNumber.Create(mItem.SourceLine));
    if mItem.HandlerFile <> '' then
    begin
      mJson.AddPair('file', mItem.HandlerFile);
      mJson.AddPair('line', TJSONNumber.Create(mItem.HandlerLine));
    end;
    mItems.AddElement(mJson);
  end;
  Result.AddPair('items', mItems);
  if Omitted > 0 then
  begin
    Result.AddPair('omitted', TJSONNumber.Create(Omitted));
  end;
  Result.AddPair('text', ToPlainText);
end;

class function THoverEventBindings.Select(const AHandlers: TArray<TEventHandler>; const AEvent,
  AComponent: string): THoverEventBindings;
var
  mHandler: TEventHandler;
begin
  Result := Default(THoverEventBindings);
  Result.Event := AEvent;
  for mHandler in AHandlers do
  begin
    if not SameText(mHandler.Event, AEvent) or ((AComponent <> '') and not SameText(mHandler.Component, AComponent))
    then
    begin
      Continue;
    end;
    if Length(Result.Items) < cMaxItems then
    begin
      Result.Items := Result.Items + [FromHandler(mHandler)];
    end
    else
    begin
      Inc(Result.Omitted);
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Internals.Hover.EventBindings', cTexts);

end.
