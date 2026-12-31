/// <summary>Satz der XMLDoc: ordnet die Abschnitte in fester Reihenfolge und baut daraus ein TAtlasDocLayout.</summary>
/// <remarks>
/// Satz der XMLDoc (#654, #770): baut aus der strukturierten Doku die Zeilen, Stücke und Links eines TAtlasDocLayout
/// (Atlas.Plugin.Documentation.Layout, dort Typen und Abfragen). TLayoutBuilder
/// (Atlas.Plugin.Documentation.Typeset.Layout) setzt Läufe mit Umbruch, Codeblöcken, Listen und Spalten; TDocSections
/// ordnet die Abschnitte in fester Reihenfolge (PARAMETER, TYPPARAMETER, RÜCKGABE, WERT, AUSNAHMEN, HINWEISE,
/// BEISPIEL, ANMERKUNG ZUR UMSETZUNG, SIEHE AUCH, BEGRÜNDUNG) und setzt den Schalter „Mehr/Weniger anzeigen“. Der
/// Inhalt einer Unit (#1921) steht zuletzt und immer offen: je Überschrift des Servers die Gruppen als Zeilen mit
/// Gruppenname und Namen.
///
/// Mit offener Signatur (#1919, hover.signatureParams) stehen PARAMETER und RÜCKGABE aus der Deklaration auch
/// zugeklappt und ohne XMLDoc unter der Beschreibung, wie bei Help Insight; der Schalter verbirgt dann nur den Rest.
/// </remarks>
unit Atlas.Plugin.Documentation.Typeset;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Plugin.Documentation.Layout;

{$SCOPEDENUMS ON}

type
  /// <summary>Was gesetzt wird: Doku, Signatur aus der Deklaration (ordnet die Parameter) und ob aufgeklappt.
  /// </summary>
  TAtlasDocContent = record
    Doc: TAtlasDoc;
    Signature: TAtlasDocSignature;
    Expanded: Boolean;
    /// <summary>Parameter und Rückgabe der Signatur immer offen, auch ohne XMLDoc (#1919).</summary>
    OpenSignature: Boolean;
    /// <summary>Tracker für Issue-Links der Begründungen (#1123); nil: sie bleiben Text.</summary>
    IssueUrl: TAtlasDocIssueUrl;
    /// <summary>Inhalt aus Doku ADoc, Signatur ASignature und aufgeklappt nach AExpanded.</summary>
    class function Create(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature;
      AExpanded: Boolean): TAtlasDocContent; static;
    /// <summary>Wie Create, die Signatur steht im Text der Deklaration ADeclaration.</summary>
    class function OfDeclaration(const ADoc: TAtlasDoc; const ADeclaration: string;
      AExpanded: Boolean): TAtlasDocContent; static;
    /// <summary>Offene Signatur mit Parametern oder Rückgabe: Diese Abschnitte stehen auch zugeklappt da.</summary>
    function SignatureShown: Boolean;
  end;

  TAtlasDocTypeset = class
  public
    /// <summary>Weitere Abschnitte außer der Beschreibung: Nur dann gibt es den Schalter.</summary>
    class function IsCollapsible(const ADoc: TAtlasDoc): Boolean; overload; static;
    /// <summary>Wie oben; bei offener Signatur zählen Parameter und Rückgabe nicht als verborgen.</summary>
    class function IsCollapsible(const AContent: TAtlasDocContent): Boolean; overload; static;
    /// <summary>Verborgenes im zugeklappten Zustand: Text und Farbe je Teil.</summary>
    class function HiddenParts(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature;
      const ALabels: TAtlasDocLabels; out AColors: TArray<TAtlasDocColor>): TArray<string>; overload; static;
    /// <summary>Wie oben; bei offener Signatur ohne Parameter und Rückgabe, die schon dastehen.</summary>
    class function HiddenParts(const AContent: TAtlasDocContent; const ALabels: TAtlasDocLabels;
      out AColors: TArray<TAtlasDocColor>): TArray<string>; overload; static;
    /// <summary>Aufgeklappt, ohne Signatur.</summary>
    class function Build(const ADoc: TAtlasDoc; AWidth: Integer; const AMetrics: TAtlasDocMetrics;
      const AMeasure: TAtlasDocMeasure; const ALabels: TAtlasDocLabels): TAtlasDocLayout; overload; static;
    /// <summary>Signatur des Inhalts ordnet die Parameter; Expanded = aufgeklappt.</summary>
    class function Build(const AContent: TAtlasDocContent; AWidth: Integer; const AMetrics: TAtlasDocMetrics;
      const AMeasure: TAtlasDocMeasure; const ALabels: TAtlasDocLabels): TAtlasDocLayout; overload; static;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Documentation.Signature,
  Atlas.Plugin.Documentation.Typeset.Layout;

type
  /// <summary>Setzt die Abschnitte einer Doku in fester Reihenfolge in einen TLayoutBuilder.</summary>
  TDocSections = class
  private
    FBuilder: TLayoutBuilder;
    FDoc: TAtlasDoc;
    FSignature: TAtlasDocSignature;
    FLabels: TAtlasDocLabels;
    FWidth: Integer;
    FMeasure: TAtlasDocMeasure;
    FName: TAtlasDocFace;
    FMono: TAtlasDocFace;
    FUI: TAtlasDocFace;
    FNameWidth: Integer;
    FTypeWidth: Integer;
    FThreeColumns: Boolean;
    FOpenSignature: Boolean;
    function Width(const AText: string; const AFace: TAtlasDocFace; APercent: Integer): Integer;
    /// <summary>Breite der Namensspalte über die ersten ACount Abschnitte, mindestens 1.</summary>
    function NameColumn(const ASections: TArray<TAtlasDocSection>; ACount: Integer; const AFace: TAtlasDocFace;
      APercent: Integer): Integer;
    function LinkCell(const ASection: TAtlasDocSection): TDocCell;
    procedure TypeAndText(const AType: string; AKind: TAtlasDocSectionKind);
    procedure ParamRow(const AName, AType: string; const ARuns: TAtlasDocRuns; ANameColor, ATextColor: TAtlasDocColor);
    procedure MeasureParams;
    procedure KnownParams(const ASections: TArray<TAtlasDocSection>);
    procedure NamedRows(const ASections: TArray<TAtlasDocSection>; ACount: Integer);
    procedure Params;
    procedure TypeParams;
    procedure ReturnsAndValue;
    procedure Exceptions;
    procedure TextSections(AKind: TAtlasDocSectionKind; const ATitle: string; AColor: TAtlasDocColor);
    procedure SeeAlso(AGap: Integer);
  public
    constructor Create(ABuilder: TLayoutBuilder; const AContent: TAtlasDocContent; const ALabels: TAtlasDocLabels;
      AWidth: Integer; const AMeasure: TAtlasDocMeasure);
    procedure Summary;
    /// <summary>Alle Abschnitte außer Beschreibung und Begründung (nur aufgeklappt).</summary>
    procedure Details(AGap: Integer);
    /// <summary>Offene Signatur zugeklappt (#1919): PARAMETER und RÜCKGABE.</summary>
    procedure SignatureSections;
    procedure Rationale(AExpanded: Boolean);
    /// <summary>Inhalt der Unit (#1921), auch zugeklappt.</summary>
    procedure UnitContents;
    procedure Toggle(AExpanded: Boolean; AGap: Integer);
    /// <summary>Herkunft der Doku am Rumpf (#2426), auch zugeklappt.</summary>
    procedure Origin(AGap: Integer);
  end;


type
  TSectionKinds = set of TAtlasDocSectionKind;

/// <summary>Verbirgt der Schalter etwas? Abschnitte der Arten AShown stehen auch zugeklappt da.</summary>
function HasHidden(const ADoc: TAtlasDoc; const AShown: TSectionKinds): Boolean;
var
  mSection: TAtlasDocSection;
  mRationale: Integer;
begin
  // Begründungen sind zugeklappt sichtbar, nur über cMaxRationale hinaus nicht.
  mRationale := 0;
  for mSection in ADoc.Sections do
  begin
    if mSection.Kind = TAtlasDocSectionKind.Rationale then
    begin
      Inc(mRationale);
    end
    else if not (mSection.Kind in AShown) then
    begin
      Exit(True);
    end;
  end;
  Result := mRationale > TAtlasDocLayout.cMaxRationale;
end;

{ TAtlasDocTypeset }

class function TAtlasDocTypeset.IsCollapsible(const ADoc: TAtlasDoc): Boolean;
begin
  // Der Inhalt einer Unit (#1921) steht immer da.
  Result := HasHidden(ADoc, [TAtlasDocSectionKind.Summary, TAtlasDocSectionKind.UnitContents]);
end;

class function TAtlasDocTypeset.IsCollapsible(const AContent: TAtlasDocContent): Boolean;
begin
  if AContent.SignatureShown then
  begin
    Result := HasHidden(AContent.Doc, [TAtlasDocSectionKind.Summary, TAtlasDocSectionKind.Param,
      TAtlasDocSectionKind.Returns, TAtlasDocSectionKind.UnitContents]);
  end
  else
  begin
    Result := IsCollapsible(AContent.Doc);
  end;
end;

function SectionsOf(const ADoc: TAtlasDoc; AKind: TAtlasDocSectionKind): TArray<TAtlasDocSection>;
var
  mSection: TAtlasDocSection;
begin
  Result := nil;
  for mSection in ADoc.Sections do
  begin
    if mSection.Kind = AKind then
    begin
      Result := Result + [mSection];
    end;
  end;
end;

/// <summary>Parameter der Doku, die die Signatur nicht kennt; ohne erkannte Signatur keine.</summary>
function UnknownParams(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature): TArray<TAtlasDocSection>;
var
  mSection: TAtlasDocSection;
begin
  Result := nil;
  if not ASignature.Known then
  begin
    Exit;
  end;
  for mSection in SectionsOf(ADoc, TAtlasDocSectionKind.Param) do
  begin
    if ASignature.IndexOf(mSection.Name) < 0 then
    begin
      Result := Result + [mSection];
    end;
  end;
end;

function ParamCount(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature): Integer;
begin
  if ASignature.Known then
  begin
    Result := Length(ASignature.Params) + Length(UnknownParams(ADoc, ASignature));
  end
  else
  begin
    Result := Length(SectionsOf(ADoc, TAtlasDocSectionKind.Param));
  end;
end;

function HasReturns(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature): Boolean;
begin
  Result := ADoc.Has(TAtlasDocSectionKind.Returns) or
    ((ASignature.ResultType <> '') and not ASignature.IsProperty);
end;

function HasValue(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature): Boolean;
begin
  Result := ADoc.Has(TAtlasDocSectionKind.Value) or ((ASignature.ResultType <> '') and ASignature.IsProperty);
end;

/// <summary>Verborgenes im zugeklappten Zustand; AOpen: Parameter und Rückgabe stehen schon da (#1919).</summary>
function CollectHiddenParts(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature;
  const ALabels: TAtlasDocLabels; AOpen: Boolean; out AColors: TArray<TAtlasDocColor>): TArray<string>;
var
  mCount: Integer;
  mParts: TArray<string>;
  mColors: TArray<TAtlasDocColor>;

  procedure Add(const AText: string; AColor: TAtlasDocColor);
  begin
    mParts := mParts + [AText];
    mColors := mColors + [AColor];
  end;

  function Counted(ACount: Integer; const AOne, AMany: string): string;
  begin
    if ACount = 1 then
    begin
      Result := Format(AOne, [ACount]);
    end
    else
    begin
      Result := Format(AMany, [ACount]);
    end;
  end;

begin
  mParts := nil;
  mColors := nil;
  mCount := 0;
  if not AOpen then
  begin
    mCount := ParamCount(ADoc, ASignature);
  end;
  if mCount > 0 then
  begin
    Add(Counted(mCount, ALabels.CountParam, ALabels.CountParams), TAtlasDocColor.Muted);
  end;
  mCount := Length(SectionsOf(ADoc, TAtlasDocSectionKind.TypeParam));
  if mCount > 0 then
  begin
    Add(Counted(mCount, ALabels.CountTypeParam, ALabels.CountTypeParams), TAtlasDocColor.Muted);
  end;
  if not AOpen and HasReturns(ADoc, ASignature) then
  begin
    Add(ALabels.ItemReturns, TAtlasDocColor.Muted);
  end;
  if HasValue(ADoc, ASignature) then
  begin
    Add(ALabels.ItemValue, TAtlasDocColor.Muted);
  end;
  mCount := Length(SectionsOf(ADoc, TAtlasDocSectionKind.Exception));
  if mCount > 0 then
  begin
    Add(Counted(mCount, ALabels.CountException, ALabels.CountExceptions), TAtlasDocColor.Error);
  end;
  if ADoc.Has(TAtlasDocSectionKind.Remarks) then
  begin
    Add(ALabels.ItemRemarks, TAtlasDocColor.Muted);
  end;
  if ADoc.Has(TAtlasDocSectionKind.Example) then
  begin
    Add(ALabels.ItemExample, TAtlasDocColor.Muted);
  end;
  if ADoc.Has(TAtlasDocSectionKind.SeeAlso) then
  begin
    Add(ALabels.ItemSeeAlso, TAtlasDocColor.Muted);
  end;
  if ADoc.Has(TAtlasDocSectionKind.ImplementationNote) then
  begin
    Add(ALabels.ItemImplementationNote, TAtlasDocColor.Muted);
  end;
  mCount := Length(SectionsOf(ADoc, TAtlasDocSectionKind.Rationale)) - TAtlasDocLayout.cMaxRationale;
  if mCount > 0 then
  begin
    Add(Counted(mCount, ALabels.CountRationale, ALabels.CountRationales), TAtlasDocColor.Muted);
  end;
  AColors := mColors;
  Result := mParts;
end;

class function TAtlasDocTypeset.HiddenParts(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature;
  const ALabels: TAtlasDocLabels; out AColors: TArray<TAtlasDocColor>): TArray<string>;
begin
  Result := CollectHiddenParts(ADoc, ASignature, ALabels, False, AColors);
end;

class function TAtlasDocTypeset.HiddenParts(const AContent: TAtlasDocContent; const ALabels: TAtlasDocLabels;
  out AColors: TArray<TAtlasDocColor>): TArray<string>;
begin
  Result := CollectHiddenParts(AContent.Doc, AContent.Signature, ALabels, AContent.SignatureShown, AColors);
end;

function SectionIndex(const ASections: TArray<TAtlasDocSection>; const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ASections) do
  begin
    if SameText(ASections[mIndex].Name, AName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

{ TDocSections }

constructor TDocSections.Create(ABuilder: TLayoutBuilder; const AContent: TAtlasDocContent;
  const ALabels: TAtlasDocLabels; AWidth: Integer; const AMeasure: TAtlasDocMeasure);
begin
  inherited Create;
  FBuilder := ABuilder;
  FDoc := AContent.Doc;
  FSignature := AContent.Signature;
  FOpenSignature := AContent.SignatureShown;
  FLabels := ALabels;
  FWidth := AWidth;
  FMeasure := AMeasure;
  FName := TAtlasDocFace.Create(TAtlasDocFont.Mono, True);
  FMono := TAtlasDocFace.Create(TAtlasDocFont.Mono);
  FUI := TAtlasDocFace.Create(TAtlasDocFont.UI);
end;

function TDocSections.Width(const AText: string; const AFace: TAtlasDocFace; APercent: Integer): Integer;
begin
  Result := Min(FMeasure(AText, AFace), FWidth * APercent div 100);
end;

function TDocSections.NameColumn(const ASections: TArray<TAtlasDocSection>; ACount: Integer;
  const AFace: TAtlasDocFace; APercent: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 1;
  for mIndex := 0 to Min(ACount, Length(ASections)) - 1 do
  begin
    Result := Max(Result, Width(ASections[mIndex].Name, AFace, APercent));
  end;
end;

function TDocSections.LinkCell(const ASection: TAtlasDocSection): TDocCell;
begin
  Result := TDocCell.OfName(ASection.Name, FMono, TAtlasDocColor.Error);
  // Klasse anklickbar, wenn der Server sie gefunden hat.
  if ASection.NameRef.HasLocation then
  begin
    Result.HasLink := True;
    Result.Link.Kind := TAtlasDocLinkKind.Ref;
    Result.Link.Target := ASection.NameRef;
  end;
end;

procedure TDocSections.TypeAndText(const AType: string; AKind: TAtlasDocSectionKind);
var
  mDocs: TArray<TAtlasDocSection>;
begin
  mDocs := SectionsOf(FDoc, AKind);
  if (AType <> '') and (Length(mDocs) > 0) then
  begin
    FBuilder.Columns([TDocCell.OfText(AType, FMono, TAtlasDocColor.Keyword),
      TDocCell.OfRuns(mDocs[0].Runs, TAtlasDocColor.Muted)],
      [Width(AType, FMono, TAtlasDocLayout.cTypeColumnPercent)]);
  end
  else if AType <> '' then
  begin
    FBuilder.Columns([TDocCell.OfText(AType, FMono, TAtlasDocColor.Keyword)], nil);
  end
  else if Length(mDocs) > 0 then
  begin
    FBuilder.Columns([TDocCell.OfRuns(mDocs[0].Runs, TAtlasDocColor.Muted)], nil);
  end;
end;

procedure TDocSections.ParamRow(const AName, AType: string; const ARuns: TAtlasDocRuns;
  ANameColor, ATextColor: TAtlasDocColor);
begin
  if FThreeColumns then
  begin
    FBuilder.Columns([TDocCell.OfName(AName, FName, ANameColor), TDocCell.OfText(AType, FMono,
      TAtlasDocColor.Muted), TDocCell.OfRuns(ARuns, ATextColor)], [FNameWidth, FTypeWidth]);
  end
  else
  begin
    FBuilder.Columns([TDocCell.OfName(AName, FName, ANameColor), TDocCell.OfRuns(ARuns, ATextColor)],
      [FNameWidth]);
  end;
end;

procedure TDocSections.MeasureParams;
var
  mParam: TAtlasDocParam;
begin
  FThreeColumns := FSignature.Known and FSignature.HasTypes;
  FNameWidth := NameColumn(SectionsOf(FDoc, TAtlasDocSectionKind.Param), MaxInt, FName,
    TAtlasDocLayout.cNameColumnPercent);
  FTypeWidth := 1;
  for mParam in FSignature.Params do
  begin
    FNameWidth := Max(FNameWidth, Width(mParam.Name, FName, TAtlasDocLayout.cNameColumnPercent));
    FTypeWidth := Max(FTypeWidth, Width(mParam.TypeText, FMono, TAtlasDocLayout.cTypeColumnPercent));
  end;
  // Der Name bleibt ganz (#3565): Wird es mit dem Typ zu breit, gibt die Typspalte nach.
  FTypeWidth := Max(1, Min(FTypeWidth, FWidth * TAtlasDocLayout.cNameTypeColumnPercent div 100 - FNameWidth));
end;

procedure TDocSections.KnownParams(const ASections: TArray<TAtlasDocSection>);
var
  mParam: TAtlasDocParam;
  mSection: TAtlasDocSection;
  mFound: Integer;
  mUndocumented: TAtlasDocRuns;
begin
  mUndocumented := [TAtlasDocRun.Create(TAtlasDocRunKind.Text, FLabels.Undocumented)];
  mUndocumented[0].Italic := True;
  // Offene Signatur ohne einen dokumentierten Parameter: Textspalte leer statt lauter „nicht dokumentiert“.
  if FOpenSignature and (Length(ASections) = 0) then
  begin
    mUndocumented := nil;
  end;
  for mParam in FSignature.Params do
  begin
    mFound := SectionIndex(ASections, mParam.Name);
    if mFound >= 0 then
    begin
      ParamRow(mParam.Name, mParam.TypeText, ASections[mFound].Runs, TAtlasDocColor.Accent, TAtlasDocColor.Text);
    end
    else
    begin
      ParamRow(mParam.Name, mParam.TypeText, mUndocumented, TAtlasDocColor.Accent, TAtlasDocColor.Muted);
    end;
  end;
  for mSection in UnknownParams(FDoc, FSignature) do
  begin
    ParamRow(mSection.Name, '', mSection.Runs, TAtlasDocColor.Warn, TAtlasDocColor.Warn);
  end;
end;

procedure TDocSections.NamedRows(const ASections: TArray<TAtlasDocSection>; ACount: Integer);
var
  mNameWidth, mIndex: Integer;
begin
  mNameWidth := NameColumn(ASections, ACount, FName, TAtlasDocLayout.cNameColumnPercent);
  for mIndex := 0 to Min(ACount, Length(ASections)) - 1 do
  begin
    FBuilder.Columns([TDocCell.OfName(ASections[mIndex].Name, FName, TAtlasDocColor.Accent),
      TDocCell.OfRuns(ASections[mIndex].Runs, TAtlasDocColor.Text)], [mNameWidth]);
  end;
end;

procedure TDocSections.Params;
var
  mSections: TArray<TAtlasDocSection>;
  mSection: TAtlasDocSection;
begin
  // PARAMETER: in der Reihenfolge der Signatur, dann unbekannte in Warnfarbe.
  if ParamCount(FDoc, FSignature) = 0 then
  begin
    Exit;
  end;
  FBuilder.Heading(FLabels.Params);
  MeasureParams;
  mSections := SectionsOf(FDoc, TAtlasDocSectionKind.Param);
  if FSignature.Known then
  begin
    KnownParams(mSections);
    Exit;
  end;
  for mSection in mSections do
  begin
    ParamRow(mSection.Name, '', mSection.Runs, TAtlasDocColor.Accent, TAtlasDocColor.Text);
  end;
end;

procedure TDocSections.TypeParams;
var
  mSections: TArray<TAtlasDocSection>;
begin
  mSections := SectionsOf(FDoc, TAtlasDocSectionKind.TypeParam);
  if Length(mSections) > 0 then
  begin
    FBuilder.Heading(FLabels.TypeParams);
    NamedRows(mSections, MaxInt);
  end;
end;

procedure TDocSections.ReturnsAndValue;
var
  mReturnType, mValueType: string;
begin
  // Bei Properties ist der Typ der Wert, sonst die Rückgabe.
  mReturnType := FSignature.ResultType;
  mValueType := '';
  if FSignature.IsProperty then
  begin
    mValueType := mReturnType;
    mReturnType := '';
  end;
  if HasReturns(FDoc, FSignature) then
  begin
    FBuilder.Heading(FLabels.Returns);
    TypeAndText(mReturnType, TAtlasDocSectionKind.Returns);
  end;
  if HasValue(FDoc, FSignature) then
  begin
    FBuilder.Heading(FLabels.Value);
    TypeAndText(mValueType, TAtlasDocSectionKind.Value);
  end;
end;

procedure TDocSections.Exceptions;
var
  mSections: TArray<TAtlasDocSection>;
  mSection: TAtlasDocSection;
  mNameWidth: Integer;
begin
  mSections := SectionsOf(FDoc, TAtlasDocSectionKind.Exception);
  if Length(mSections) = 0 then
  begin
    Exit;
  end;
  FBuilder.Heading(FLabels.Exceptions);
  mNameWidth := NameColumn(mSections, MaxInt, FMono, TAtlasDocLayout.cExceptionColumnPercent);
  for mSection in mSections do
  begin
    FBuilder.Columns([LinkCell(mSection), TDocCell.OfRuns(mSection.Runs, TAtlasDocColor.Muted)], [mNameWidth]);
  end;
end;

procedure TDocSections.TextSections(AKind: TAtlasDocSectionKind; const ATitle: string; AColor: TAtlasDocColor);
var
  mSections: TArray<TAtlasDocSection>;
  mSection: TAtlasDocSection;
begin
  mSections := SectionsOf(FDoc, AKind);
  if Length(mSections) = 0 then
  begin
    Exit;
  end;
  FBuilder.Heading(ATitle);
  for mSection in mSections do
  begin
    FBuilder.Section(mSection, AColor);
  end;
end;

procedure TDocSections.SeeAlso(AGap: Integer);
var
  mSections: TArray<TAtlasDocSection>;
  mIndex: Integer;
begin
  // SIEHE AUCH in einer Zeile mit den Verweisen.
  mSections := SectionsOf(FDoc, TAtlasDocSectionKind.SeeAlso);
  if Length(mSections) = 0 then
  begin
    Exit;
  end;
  FBuilder.SetBase(0);
  FBuilder.Gap(AGap);
  FBuilder.AddSpan(FLabels.SeeAlso, TAtlasDocFace.Heading, TAtlasDocColor.Muted, False, -1);
  FBuilder.AddSpan('  ', FUI, TAtlasDocColor.Muted, False, -1);
  for mIndex := 0 to High(mSections) do
  begin
    if mIndex > 0 then
    begin
      FBuilder.AddWords(', ', FUI, TAtlasDocColor.Muted);
    end;
    FBuilder.FlowRuns(mSections[mIndex].Runs, TAtlasDocColor.Text);
  end;
  FBuilder.NewLine;
end;

procedure TDocSections.Summary;
var
  mSection: TAtlasDocSection;
begin
  for mSection in SectionsOf(FDoc, TAtlasDocSectionKind.Summary) do
  begin
    FBuilder.Section(mSection, TAtlasDocColor.Text);
  end;
end;

procedure TDocSections.Details(AGap: Integer);
begin
  Params;
  TypeParams;
  ReturnsAndValue;
  Exceptions;
  TextSections(TAtlasDocSectionKind.Remarks, FLabels.Remarks, TAtlasDocColor.Muted);
  TextSections(TAtlasDocSectionKind.Example, FLabels.Example, TAtlasDocColor.Text);
  TextSections(TAtlasDocSectionKind.ImplementationNote, FLabels.ImplementationNote, TAtlasDocColor.Muted);
  SeeAlso(AGap);
end;

procedure TDocSections.Origin(AGap: Integer);
var
  mText: string;
begin
  // Herkunft der Doku am Rumpf (#2426): letzte Zeile, rechtsbündig, grau.
  if FDoc.Origin = '' then
  begin
    Exit;
  end;
  mText := Format(FLabels.DocAtBody, [FDoc.Origin]);
  FBuilder.Gap(AGap);
  FBuilder.SetBase(Max(0, FWidth - FMeasure(mText, FUI)));
  FBuilder.AddSpan(mText, FUI, TAtlasDocColor.Muted, False, -1);
  FBuilder.NewLine;
  FBuilder.SetBase(0);
end;

procedure TDocSections.SignatureSections;
var
  mReturnType: string;
begin
  Params;
  if HasReturns(FDoc, FSignature) then
  begin
    mReturnType := '';
    if not FSignature.IsProperty then
    begin
      mReturnType := FSignature.ResultType;
    end;
    FBuilder.Heading(FLabels.Returns);
    TypeAndText(mReturnType, TAtlasDocSectionKind.Returns);
  end;
end;

procedure TDocSections.Rationale(AExpanded: Boolean);
var
  mSections: TArray<TAtlasDocSection>;
  mShown: Integer;
begin
  // BEGRÜNDUNG (#1123) nach der XMLDoc; zugeklappt die ersten cMaxRationale.
  mSections := SectionsOf(FDoc, TAtlasDocSectionKind.Rationale);
  if Length(mSections) = 0 then
  begin
    Exit;
  end;
  FBuilder.Heading(FLabels.Rationale);
  mShown := Length(mSections);
  if not AExpanded then
  begin
    mShown := Min(mShown, TAtlasDocLayout.cMaxRationale);
  end;
  NamedRows(mSections, mShown);
end;

procedure TDocSections.UnitContents;
var
  mSections: TArray<TAtlasDocSection>;
  mFirst, mLast: Integer;
begin
  // Gruppen unter derselben Überschrift folgen aufeinander; je Überschrift eine Tabelle.
  mSections := SectionsOf(FDoc, TAtlasDocSectionKind.UnitContents);
  mFirst := 0;
  while mFirst <= High(mSections) do
  begin
    mLast := mFirst;
    while (mLast < High(mSections)) and (mSections[mLast + 1].Heading = mSections[mFirst].Heading) do
    begin
      Inc(mLast);
    end;
    FBuilder.Heading(mSections[mFirst].Heading);
    NamedRows(Copy(mSections, mFirst, mLast - mFirst + 1), MaxInt);
    mFirst := mLast + 1;
  end;
end;

procedure TDocSections.Toggle(AExpanded: Boolean; AGap: Integer);
var
  mToggle: TAtlasDocLink;
  mParts: TArray<string>;
  mColors: TArray<TAtlasDocColor>;
  mIndex: Integer;
begin
  // Schalter: zugeklappt mit dem, was verborgen ist.
  mToggle := Default(TAtlasDocLink);
  mToggle.Kind := TAtlasDocLinkKind.Toggle;
  FBuilder.SetBase(0);
  FBuilder.Gap(AGap);
  if AExpanded then
  begin
    FBuilder.AddWhole(FLabels.Less, FUI, TAtlasDocColor.Accent, FBuilder.AddLink(mToggle));
    FBuilder.NewLine;
    Exit;
  end;
  FBuilder.AddWhole(FLabels.More, FUI, TAtlasDocColor.Accent, FBuilder.AddLink(mToggle));
  mParts := CollectHiddenParts(FDoc, FSignature, FLabels, FOpenSignature, mColors);
  if Length(mParts) > 0 then
  begin
    FBuilder.AddSpan('   ', FUI, TAtlasDocColor.Muted, False, -1);
  end;
  for mIndex := 0 to High(mParts) do
  begin
    if mIndex > 0 then
    begin
      FBuilder.AddWords(TAtlasDocLayout.cSeparator, FUI, TAtlasDocColor.Muted);
    end;
    FBuilder.AddWords(mParts[mIndex], FUI, mColors[mIndex]);
  end;
  FBuilder.NewLine;
end;

{ TAtlasDocContent }

class function TAtlasDocContent.Create(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature;
  AExpanded: Boolean): TAtlasDocContent;
begin
  Result.Doc := ADoc;
  Result.Signature := ASignature;
  Result.Expanded := AExpanded;
  Result.OpenSignature := False;
end;

class function TAtlasDocContent.OfDeclaration(const ADoc: TAtlasDoc; const ADeclaration: string;
  AExpanded: Boolean): TAtlasDocContent;
begin
  Result := Create(ADoc, TAtlasDocSignatures.Parse(ADeclaration), AExpanded);
end;

function TAtlasDocContent.SignatureShown: Boolean;
begin
  Result := OpenSignature and Signature.Known and ((Length(Signature.Params) > 0) or
    ((Signature.ResultType <> '') and not Signature.IsProperty));
end;

/// <summary>Klartext einer Zeile anhängen und die Anfänge der Stücke darin merken; ein Sprung in eine andere
/// Spalte wird zum Tabulator.</summary>
procedure AppendLineText(var ALine: TAtlasDocLine; AText: TStringBuilder);
var
  mPen, mIndex: Integer;
  mSpan: TAtlasDocSpan;
begin
  if AText.Length > 0 then
  begin
    AText.Append(#13#10);
  end;
  mPen := -1;
  for mIndex := 0 to High(ALine.Spans) do
  begin
    mSpan := ALine.Spans[mIndex];
    if (mPen >= 0) and (mSpan.Left > mPen + 1) and (AText.Length > 0) and
      not CharInSet(AText.Chars[AText.Length - 1], [' ', #9]) then
    begin
      AText.Append(#9);
    end;
    ALine.Spans[mIndex].TextStart := AText.Length;
    AText.Append(mSpan.Text);
    mPen := mSpan.Right;
  end;
end;

/// <summary>Leere Zeilen am Ende weg; dann Positionen, Höhe und Klartext.</summary>
procedure PlaceLines(var ALayout: TAtlasDocLayout);
var
  mY, mIndex: Integer;
  mText: TStringBuilder;
begin
  while (Length(ALayout.Lines) > 0) and (Length(ALayout.Lines[High(ALayout.Lines)].Spans) = 0) do
  begin
    SetLength(ALayout.Lines, Length(ALayout.Lines) - 1);
  end;
  if Length(ALayout.Lines) > 0 then
  begin
    ALayout.Lines[0].GapBefore := 0;
  end;
  mY := 0;
  mText := TStringBuilder.Create;
  try
    for mIndex := 0 to High(ALayout.Lines) do
    begin
      Inc(mY, ALayout.Lines[mIndex].GapBefore);
      ALayout.Lines[mIndex].Top := mY;
      Inc(mY, ALayout.Lines[mIndex].Height);
      AppendLineText(ALayout.Lines[mIndex], mText);
    end;
    ALayout.Text := mText.ToString;
  finally
    mText.Free;
  end;
  ALayout.Height := mY;
end;

class function TAtlasDocTypeset.Build(const ADoc: TAtlasDoc; AWidth: Integer; const AMetrics: TAtlasDocMetrics;
  const AMeasure: TAtlasDocMeasure; const ALabels: TAtlasDocLabels): TAtlasDocLayout;
begin
  Result := Build(TAtlasDocContent.Create(ADoc, Default(TAtlasDocSignature), True), AWidth, AMetrics, AMeasure,
    ALabels);
end;

/// <summary>Doku ADoc mit den Adressen der Issue-Links (#1123) aus AIssueUrl; ohne Adresse werden sie Text.</summary>
function WithIssueUrls(const ADoc: TAtlasDoc; const AIssueUrl: TAtlasDocIssueUrl): TAtlasDoc;
var
  mSection, mIndex: Integer;
  mRuns: TAtlasDocRuns;
begin
  Result := ADoc;
  // Eigene Arrays: Der Aufrufer behält seine Doku.
  Result.Sections := Copy(ADoc.Sections);
  for mSection := 0 to High(Result.Sections) do
  begin
    mRuns := Copy(Result.Sections[mSection].Runs);
    for mIndex := 0 to High(mRuns) do
    begin
      if (mRuns[mIndex].Kind = TAtlasDocRunKind.Link) and TAtlasDocIssueLinks.IsIssue(mRuns[mIndex].Target) then
      begin
        mRuns[mIndex].Target := TAtlasDocIssueLinks.Url(AIssueUrl, mRuns[mIndex].Target);
        if mRuns[mIndex].Target = '' then
        begin
          mRuns[mIndex].Kind := TAtlasDocRunKind.Text;
        end;
      end;
    end;
    Result.Sections[mSection].Runs := mRuns;
  end;
end;

class function TAtlasDocTypeset.Build(const AContent: TAtlasDocContent; AWidth: Integer;
  const AMetrics: TAtlasDocMetrics; const AMeasure: TAtlasDocMeasure;
  const ALabels: TAtlasDocLabels): TAtlasDocLayout;
var
  mBuilder: TLayoutBuilder;
  mSections: TDocSections;
  mContent: TAtlasDocContent;
begin
  Result := Default(TAtlasDocLayout);
  if AContent.Doc.IsEmpty and not AContent.SignatureShown then
  begin
    Exit;
  end;
  Result.Collapsible := IsCollapsible(AContent);
  Result.Expanded := AContent.Expanded or not Result.Collapsible;
  mBuilder := nil;
  mSections := nil;
  try
    mBuilder := TLayoutBuilder.Create(AWidth, AMetrics, AMeasure);
    mContent := AContent;
    mContent.Doc := WithIssueUrls(AContent.Doc, AContent.IssueUrl);
    mSections := TDocSections.Create(mBuilder, mContent, ALabels, AWidth, AMeasure);
    mSections.Summary;
    if Result.Expanded and Result.Collapsible then
    begin
      mSections.Details(AMetrics.SectionGap);
    end
    else if AContent.SignatureShown then
    begin
      mSections.SignatureSections;
    end;
    mSections.Rationale(Result.Expanded);
    mSections.UnitContents;
    if Result.Collapsible then
    begin
      mSections.Toggle(Result.Expanded, AMetrics.SectionGap);
    end;
    mSections.Origin(AMetrics.SectionGap);
    Result.Lines := mBuilder.Lines;
    Result.Links := mBuilder.Links;
  finally
    mSections.Free;
    mBuilder.Free;
  end;
  PlaceLines(Result);
end;

end.
