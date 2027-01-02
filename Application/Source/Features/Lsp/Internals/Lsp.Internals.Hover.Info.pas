/// <summary>Inhalt eines Hovers (THoverInfo) und seine Darstellungen: Markdown, Klartext für Clients ohne Markdown
/// (#175) und die Teile für den Atlas-Tooltip (#442).</summary>
/// <remarks>
/// Inhalt eines Hovers (THoverInfo) und seine Darstellungen: Markdown, Klartext
/// für Clients ohne Markdown (#175) und die Teile für den Atlas-Tooltip
/// (atlas, #442, #588). Gesammelt wird der Inhalt in Lsp.Internals.Hover.Lookup,
/// beantwortet wird die Anfrage in Lsp.Adapters.Hover.</remarks>
unit Lsp.Internals.Hover.Info;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Pascal.XmlDoc,
  Lsp.Internals.Documentation,
  Lsp.Internals.HoverTypes,
  Atlas.Common.Index.PublishedMembers,
  Atlas.Common.Index.PublishedMembersCache,
  Lsp.Internals.Hover.MemberTable,
  Atlas.Common.Semantics.RaisedExceptions,
  Atlas.Common.Semantics.RaiseAnalysis,
  Atlas.Common.Semantics.RoutineEffects,
  Atlas.Common.Semantics.EffectAnalysis,
  Lsp.Internals.Hover.UnitContents,
  Lsp.Internals.Hover.Bindings,
  Lsp.Internals.Hover.EventBindings,
  Atlas.Common.Rationale.Contract,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Zwischenspeicher der Rümpfe für die Wirkungen (#3928).</summary>
  THoverEffectCache = TEffectCache;

  /// <summary>Womit der Hover sucht: Namensauflösung, Index und Lesen anderer Dateien (darf nil sein).</summary>
  THoverSource = record
    Resolver: TNameResolver;
    Index: ISymbolIndex;
    ReadText: TDocumentReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    /// <summary>hints.xmlDocAtBody (#2426): Doku über dem Methodenrumpf zeigen; Create setzt True.</summary>
    XmlDocAtBody: Boolean;
    /// <summary>hints.genericBindings (#2566): Typargumente bei Mitgliedern generischer Typen einsetzen; Create
    /// setzt True.</summary>
    GenericBindings: Boolean;
    /// <summary>hints.eventBindings (#2592): verdrahtete Handler einer Ereignis-Eigenschaft; Create setzt True.
    /// </summary>
    EventBindings: Boolean;
    /// <summary>hints.typeMembers (#3076): Mitglieder von Records, Klassen und Interfaces; Create setzt True.
    /// </summary>
    TypeMembers: Boolean;
    /// <summary>hints.raises und hints.raisesDepth (#2598): „Kann auslösen“ über Routinen; Create setzt True und
    /// TRaiseAnalysis.cDefaultDepth.</summary>
    Raises: Boolean;
    RaisesDepth: Integer;
    /// <summary>Zwischenspeicher der Rümpfe über Anfragen hinweg; nil = nur innerhalb des Hovers.</summary>
    RaiseCache: TRaiseCache;
    /// <summary>hints.effects (#3928): Zeile „Wirkungen: …“ über Routinen; Create setzt True.</summary>
    Effects: Boolean;
    /// <summary>Zwischenspeicher der Rümpfe für die Wirkungen; nil = nur innerhalb des Hovers.</summary>
    EffectCache: TEffectCache;
    /// <summary>Zwischenspeicher der published-Mitglieder und Message-Handler; nil = nur innerhalb des Hovers.</summary>
    MemberCache: TPublishedMembersCache;
    /// <summary>Wirkungen der Routine ARoutine über TEffectAnalysis.cDefaultDepth Ebenen (#3928), dazu die Klassen
    /// aus ARaises; AReadText liest auch die Datei des Hovers.</summary>
    function EffectsOf(const AReadText: TDocumentReadText; const ARoutine: TResolvedSymbol;
      const ARaises: TRaisedExceptions): TRoutineEffects;
    /// <summary>Quelle mit Namensauflösung AResolver (bleibt beim Aufrufer), Index und Leser für andere Dateien; alle
    /// Zusatzabschnitte (Typargumente, Handler, Exceptions …) an.</summary>
    class function Create(AResolver: TNameResolver; const AIndex: ISymbolIndex;
      const AReadText: TDocumentReadText): THoverSource; static;
  end;

  THoverInfo = record
    Declaration: string;
    /// <summary>Dokumentation als Markdown (bei Unit-Namen der Dateiname).</summary>
    Documentation: string;
    /// <summary>XMLDoc der Deklaration samt inheritdoc (#654); leer ohne Kommentar.</summary>
    Doc: TXmlDoc;
    /// <summary>Fundorte der cref-Verweise in Doc.</summary>
    DocTargets: TArray<TDocTarget>;
    /// <summary>Unit der Deklaration, wenn sie nicht die aktuelle ist.</summary>
    UnitName: string;
    /// <summary>Markdown mit published-Properties und Ereignissen bei Klassen; sonst ''.</summary>
    Members: string;
    /// <summary>Dieselben Mitglieder und die Standard-Property strukturiert für den Atlas-Tooltip (#110).</summary>
    PublishedItems: TArray<TPublishedMember>;
    DefaultProperty: string;
    /// <summary>Von der Hover-Stelle sichtbare Mitglieder eines Records, einer Klasse oder eines Interfaces (#3076);
    /// im Markdown nur ohne published-Ansicht.</summary>
    MemberTable: TMemberTable;
    /// <summary>Link zur DocWiki bei RTL- und VCL-Symbolen (#27); sonst ''.</summary>
    DocWikiUrl: string;
    /// <summary>Microsoft-Link und 64-Bit-Hinweis bei Windows-API-Funktionen (#120); sonst ''.</summary>
    WinApi: string;
    /// <summary>Message-Handler der Klasse als Markdown (#36); sonst ''.</summary>
    Messages: string;
    /// <summary>Wert bei Zahlen, Konstanten und Aufzählungswerten (#38); sonst ''.</summary>
    Value: string;
    /// <summary>Hinweis bei deprecated, platform, experimental (#38); sonst ''.</summary>
    Deprecation: string;
    /// <summary>In der Formulardatei gesetzte Werte eines Komponentenfelds (#126); sonst ''.</summary>
    FormValues: string;
    /// <summary>Konstruktoren der Attributklasse auf einem Attribut (#119); sonst ''.</summary>
    Constructors: string;
    /// <summary>Art für Badge und Kopfzeile (#588), siehe TLspHoverTypes.KindOf; '' wenn unbekannt.</summary>
    Kind: string;
    /// <summary>VCL, FMX oder RTL; '' bei eigenen Units.</summary>
    Origin: string;
    /// <summary>Fundort des Namens der Deklaration (0-basiert); FileName '' ohne.</summary>
    FileName: string;
    Line: Integer;
    Character: Integer;
    /// <summary>Typnamen in Declaration mit Fundort.</summary>
    Links: TArray<THoverLink>;
    /// <summary>Typ, dessen Kette Ancestors zeigt: der Typ selbst bzw. bei "class of T" T.</summary>
    ChainOf: string;
    /// <summary>Vererbungskette ab ChainOf aufwärts; leer bei anderen Arten.</summary>
    Ancestors: TArray<THoverTypeRef>;
    /// <summary>Begründungen der Deklaration bzw. Unit (#1123); InfoAt liefert alle aus dem Index, HandleHover
    /// filtert nach den Einstellungen.</summary>
    Rationale: TArray<TRationaleEntry>;
    /// <summary>Dateien im ADR-Ordner für die Verweise in Rationale; leer ohne Ordner.</summary>
    AdrFiles: TArray<string>;
    /// <summary>Neu zugewiesener Name an der Stelle (#712): Ziel wie in highlight.reassigned.targets (locals,
    /// loopVars, valueParams, varParams, fields); '' ohne.</summary>
    ReassignedTarget: string;
    /// <summary>Zahl der schreibenden Stellen und ihre Zeilen (ab 0).</summary>
    ReassignedWrites: Integer;
    ReassignedLines: TArray<Integer>;
    /// <summary>Inhalt der Unit beim Hover über einen Unit-Namen (#1921); InfoAt liefert alles
    /// (THoverUnitMode.All), HandleHover wählt nach hints.unitContents aus.</summary>
    UnitContents: THoverUnitContents;
    /// <summary>Eingesetzte Typargumente (#2566); Declaration enthält sie schon, Bindings.Generic ist das
    /// Original.</summary>
    Bindings: THoverBindings;
    /// <summary>Verdrahtete Handler einer Ereignis-Eigenschaft (#2592); IsEmpty bei anderen Symbolen.</summary>
    EventBindings: THoverEventBindings;
    /// <summary>Exceptions, die eine Routine auslösen kann (#2598); leer sonst.</summary>
    Raises: TRaisedExceptions;
    /// <summary>Wirkungen einer Routine (#3928); leer sonst.</summary>
    Effects: TRoutineEffects;
    /// <summary>True, wenn eine Deklaration gefunden wurde; sonst zeigt der Hover nichts.</summary>
    function Found: Boolean;
    /// <summary>Hover als Markdown: Deklaration als Pascal-Block, dann die übrigen Abschnitte (Typargumente, Doku,
    /// Werte, Handler …) durch Linien getrennt.</summary>
    function ToMarkdown: string;
    /// <summary>Text ohne Markdown-Auszeichnung; ohne Windows-API, Formularwerte und Konstruktoren.</summary>
    function ToPlainText: string;
    /// <summary>Teile für den Atlas-Tooltip (#442): Doku strukturiert in documentation (#654) und als Klartext in
    /// documentationText, Hinweis als Klartext. Der Aufrufer übernimmt das Objekt.</summary>
    function ToAtlasJson: TJSONObject;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Text.Json,
  Lsp.Internals.Hover.Raises,
  Lsp.Internals.Hover.Rationale,
  Lsp.Internals.IdeUnits.Source,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  THoverInfoText = (Value);

{$SCOPEDENUMS OFF}

const
  cTexts: array[THoverInfoText] of TAtlasText = (
    (De: 'Wert: '; En: 'Value: '));

// Entfernt nur die Auszeichnung, die der Hover selbst erzeugt: **fett** (Veraltet,
// Überschriften), *Name*: am Absatzanfang (Parameter) und `Code`. Andere Zeichen aus
// dem Kommentar bleiben stehen, z. B. das * in "(Gallery.Page.*)" (in der IDE gesehen).
function StripMarkdown(const AText: string): string;
begin
  Result := TRegEx.Replace(AText, '\*\*([^*\n]+)\*\*', '$1');
  Result := TRegEx.Replace(Result, '(^|\n)\*([^*\n]+)\*:', '$1$2:');
  Result := TRegEx.Replace(Result, '`([^`\n]*)`', '$1');
end;

/// <summary>AFileName für das Plugin; '' für Ersatz-Units der IDE (atlas-ide:…), die es nicht als Datei gibt:
/// kein Sprungziel.</summary>
function LocationFile(const AFileName: string): string;
begin
  Result := AFileName;
  if TIdeUnitPaths.IsIdePath(AFileName) then
  begin
    Result := '';
  end;
end;

function TypeRefJson(const ARef: THoverTypeRef): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', ARef.Name);
  if ARef.UnitName <> '' then
  begin
    Result.AddPair('unit', ARef.UnitName);
  end;
  Result.AddPair('file', LocationFile(ARef.FileName));
  Result.AddPair('line', TJSONNumber.Create(ARef.Line));
  Result.AddPair('character', TJSONNumber.Create(ARef.Character));
end;

/// <summary>Doku strukturiert und als Klartext (#654), dahinter die Begründungen als eigene Abschnitte (#1123),
/// auch ohne XMLDoc.</summary>
procedure AddDocumentation(AObject: TJSONObject; const AInfo: THoverInfo);
var
  mDocumentation: TJSONObject;
begin
  mDocumentation := nil;
  if not AInfo.Doc.IsEmpty then
  begin
    mDocumentation := TLspDocumentation.ToJson(AInfo.Doc, AInfo.DocTargets);
    AObject.AddPair('documentation', mDocumentation);
    AObject.AddPair('documentationText', AInfo.Doc.ToPlainText);
  end
  else if AInfo.Documentation <> '' then
  begin
    AObject.AddPair('documentationText', StripMarkdown(AInfo.Documentation));
  end;
  if (Length(AInfo.Rationale) = 0) and AInfo.UnitContents.IsEmpty then
  begin
    Exit;
  end;
  if mDocumentation = nil then
  begin
    mDocumentation := TJSONObject.Create;
    mDocumentation.AddPair('sections', TJSONArray.Create);
    AObject.AddPair('documentation', mDocumentation);
  end;
  THoverRationale.AddSections(TJSONArray(mDocumentation.GetValue('sections')), AInfo.Rationale, AInfo.AdrFiles);
  // Inhalt der Unit (#1921) als eigene Abschnitte hinter den Begründungen.
  AInfo.UnitContents.AddSections(TJSONArray(mDocumentation.GetValue('sections')));
end;

/// <summary>Fundort der Deklaration, wenn bekannt.</summary>
procedure AddLocation(AObject: TJSONObject; const AInfo: THoverInfo);
begin
  if LocationFile(AInfo.FileName) <> '' then
  begin
    AObject.AddPair('file', AInfo.FileName);
    AObject.AddPair('line', TJSONNumber.Create(AInfo.Line));
    AObject.AddPair('character', TJSONNumber.Create(AInfo.Character));
  end;
end;

/// <summary>Typverweise in der Deklaration mit Start und Länge.</summary>
procedure AddLinks(AObject: TJSONObject; const ALinks: TArray<THoverLink>);
var
  mLinks: TJSONArray;
  mLink: THoverLink;
  mItem: TJSONObject;
begin
  if Length(ALinks) = 0 then
  begin
    Exit;
  end;
  mLinks := TJSONArray.Create;
  for mLink in ALinks do
  begin
    mItem := TypeRefJson(mLink.Target);
    mItem.AddPair('start', TJSONNumber.Create(mLink.Start));
    mItem.AddPair('length', TJSONNumber.Create(mLink.Length));
    mLinks.AddElement(mItem);
  end;
  AObject.AddPair('links', mLinks);
end;

/// <summary>Vererbungskette ab ChainOf.</summary>
procedure AddAncestors(AObject: TJSONObject; const AInfo: THoverInfo);
var
  mAncestors: TJSONArray;
  mAncestor: THoverTypeRef;
begin
  if Length(AInfo.Ancestors) = 0 then
  begin
    Exit;
  end;
  AObject.AddPair('chainOf', AInfo.ChainOf);
  mAncestors := TJSONArray.Create;
  for mAncestor in AInfo.Ancestors do
  begin
    mAncestors.AddElement(TypeRefJson(mAncestor));
  end;
  AObject.AddPair('ancestors', mAncestors);
end;

/// <summary>Neu zugewiesener Name (#712): Ziel, Zahl der Zuweisungen und ihre Zeilen.</summary>
procedure AddReassigned(AObject: TJSONObject; const AInfo: THoverInfo);
var
  mItem: TJSONObject;
  mWritten: TJSONArray;
  mLine: Integer;
begin
  if AInfo.ReassignedTarget = '' then
  begin
    Exit;
  end;
  mItem := TJSONObject.Create;
  mItem.AddPair('target', AInfo.ReassignedTarget);
  mItem.AddPair('writes', TJSONNumber.Create(AInfo.ReassignedWrites));
  mWritten := TJSONArray.Create;
  for mLine in AInfo.ReassignedLines do
  begin
    mWritten.Add(mLine);
  end;
  mItem.AddPair('lines', mWritten);
  AObject.AddPair('reassigned', mItem);
end;

{ THoverSource }

class function THoverSource.Create(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const AReadText: TDocumentReadText): THoverSource;
begin
  Result.Resolver := AResolver;
  Result.Index := AIndex;
  Result.ReadText := AReadText;
  Result.SourceOf := nil;
  Result.XmlDocAtBody := True;
  Result.GenericBindings := True;
  Result.EventBindings := True;
  Result.TypeMembers := True;
  Result.Raises := True;
  Result.RaisesDepth := TRaiseAnalysis.cDefaultDepth;
  Result.RaiseCache := nil;
  Result.Effects := True;
  Result.EffectCache := nil;
  Result.MemberCache := nil;
end;

function THoverSource.EffectsOf(const AReadText: TDocumentReadText; const ARoutine: TResolvedSymbol;
  const ARaises: TRaisedExceptions): TRoutineEffects;
var
  mSource: TEffectSource;
  mIndex: Integer;
begin
  mSource := TEffectSource.Create(Resolver, Index, AReadText, EffectCache, TEffectAnalysis.cDefaultDepth);
  mSource.Cancelled := TJsonRpcCurrentRequest.Cancelled();
  Result := TEffectAnalysis.Collect(mSource, ARoutine);
  // Ein abgebrochener Lauf ist unvollständig: kein Teilergebnis.
  TJsonRpcCurrentRequest.ThrowIfCancellationRequested;
  SetLength(Result.Raises, Length(ARaises.Items));
  for mIndex := 0 to High(ARaises.Items) do
  begin
    Result.Raises[mIndex] := ARaises.Items[mIndex].ClassName;
  end;
end;

{ THoverInfo }

function THoverInfo.Found: Boolean;
begin
  Result := Declaration <> '';
end;

/// <summary>AText mit ASeparator und APart dahinter; ohne APart unverändert.</summary>
function WithPart(const AText, ASeparator, APart: string): string;
begin
  Result := AText;
  if APart <> '' then
  begin
    Result := Result + ASeparator + APart;
  end;
end;

function THoverInfo.ToMarkdown: string;
const
  cRule = #10#10 + '---' + #10#10;
begin
  Result := '```pascal' + #10 + Declaration + #10 + '```';
  if not Bindings.IsEmpty then
  begin
    Result := Result + #10#10 + '*' + Bindings.LineText + '*';
  end;
  if Deprecation <> '' then
  begin
    Result := Result + #10#10 + Deprecation;
  end;
  Result := WithPart(Result, #10#10, Effects.ToMarkdown);
  if Value <> '' then
  begin
    Result := Result + #10#10 + cTexts[THoverInfoText.Value].Text + '`' + Value + '`';
  end;
  if Documentation <> '' then
  begin
    Result := Result + #10#10 + Documentation;
  end;
  if Length(Rationale) > 0 then
  begin
    Result := Result + #10#10 + THoverRationale.ToMarkdown(Rationale);
  end;
  if UnitName <> '' then
  begin
    Result := Result + #10#10 + 'Unit `' + UnitName + '`';
  end;
  if DocWikiUrl <> '' then
  begin
    Result := Result + #10#10 + '[DocWiki](' + DocWikiUrl + ')';
  end;
  if not UnitContents.IsEmpty then
  begin
    Result := Result + #10#10 + '---' + #10#10 + UnitContents.ToMarkdown;
  end;
  if WinApi <> '' then
  begin
    Result := Result + #10#10 + WinApi;
  end;
  // Mitglieder aller Art nur ohne published-Ansicht (#3076).
  Result := WithPart(Result, cRule, Members);
  if Members = '' then
  begin
    Result := WithPart(Result, cRule, MemberTable.ToMarkdown);
  end;
  Result := WithPart(Result, cRule, Messages);
  Result := WithPart(Result, cRule, FormValues);
  Result := WithPart(Result, cRule, EventBindings.ToMarkdown);
  Result := WithPart(Result, cRule, THoverRaises.ToMarkdown(Raises));
  if Constructors <> '' then
  begin
    Result := Result + #10#10 + '```pascal' + #10 + Constructors + #10 + '```';
  end;
end;

function THoverInfo.ToPlainText: string;
begin
  Result := Declaration;
  // Original und Bindung als zweite und dritte Zeile (#2566).
  if not Bindings.IsEmpty then
  begin
    Result := Result + #10 + Bindings.Generic + #10 + Bindings.LineText;
  end;
  if Deprecation <> '' then
  begin
    Result := Result + #10#10 + StripMarkdown(Deprecation);
  end;
  Result := WithPart(Result, #10#10, Effects.ToPlainText);
  if Value <> '' then
  begin
    Result := Result + #10#10 + cTexts[THoverInfoText.Value].Text + Value;
  end;
  if not Doc.IsEmpty then
  begin
    Result := Result + #10#10 + Doc.ToPlainText;
  end
  else if Documentation <> '' then
  begin
    Result := Result + #10#10 + StripMarkdown(Documentation);
  end;
  if Length(Rationale) > 0 then
  begin
    Result := Result + #10#10 + THoverRationale.ToPlainText(Rationale);
  end;
  if UnitName <> '' then
  begin
    Result := Result + #10#10 + 'Unit ' + UnitName;
  end;
  if DocWikiUrl <> '' then
  begin
    Result := Result + #10#10 + 'DocWiki: ' + DocWikiUrl;
  end;
  if not UnitContents.IsEmpty then
  begin
    Result := Result + #10#10 + UnitContents.ToPlainText;
  end;
  if Members <> '' then
  begin
    Result := Result + #10#10 + StripMarkdown(Members);
  end
  else if not MemberTable.IsEmpty then
  begin
    Result := Result + #10#10 + StripMarkdown(MemberTable.ToMarkdown);
  end;
  if Messages <> '' then
  begin
    Result := Result + #10#10 + StripMarkdown(Messages);
  end;
  if not EventBindings.IsEmpty then
  begin
    Result := Result + #10#10 + EventBindings.ToPlainText;
  end;
  Result := WithPart(Result, #10#10, StripMarkdown(THoverRaises.ToMarkdown(Raises)));
end;

function THoverInfo.ToAtlasJson: TJSONObject;
var
  mMembers, mBindings, mEvents, mTypeMembers, mRaises, mEffects: TJSONObject;
  mView: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair('declaration', Declaration);
  mBindings := Bindings.ToJson;
  if mBindings <> nil then
  begin
    Result.AddPair('bindings', mBindings);
  end;
  TJsonBuild.AddText(Result, 'unit', UnitName);
  // Strukturiert für die volle Anzeige, Klartext für die Kurzform (#654).
  AddDocumentation(Result, Self);
  TJsonBuild.AddText(Result, 'value', Value);
  if Deprecation <> '' then
  begin
    Result.AddPair('deprecation', StripMarkdown(Deprecation));
  end;
  TJsonBuild.AddText(Result, 'kind', Kind);
  TJsonBuild.AddText(Result, 'origin', Origin);
  AddLocation(Result, Self);
  TJsonBuild.AddText(Result, 'docWiki', DocWikiUrl);
  AddLinks(Result, Links);
  // published-Properties und Ereignisse (#110).
  mMembers := TPublishedMembers.ToJson(PublishedItems, DefaultProperty);
  if mMembers <> nil then
  begin
    Result.AddPair('published', mMembers);
  end;
  // Alle sichtbaren Mitglieder (#3076); Komponenten zeigen zuerst die published-Ansicht.
  mView := 'members';
  if Length(PublishedItems) > 0 then
  begin
    mView := 'published';
  end;
  mTypeMembers := MemberTable.ToJson(mView);
  if mTypeMembers <> nil then
  begin
    Result.AddPair('members', mTypeMembers);
  end;
  AddAncestors(Result, Self);
  AddReassigned(Result, Self);
  mEvents := EventBindings.ToJson;
  if mEvents <> nil then
  begin
    Result.AddPair('eventBindings', mEvents);
  end;
  mRaises := THoverRaises.ToJson(Raises);
  if mRaises <> nil then
  begin
    Result.AddPair('raises', mRaises);
  end;
  mEffects := Effects.ToJson;
  if mEffects <> nil then
  begin
    Result.AddPair('effects', mEffects);
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Internals.Hover.Info', cTexts);

end.
