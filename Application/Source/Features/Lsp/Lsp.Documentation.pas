unit Lsp.Documentation;

// XMLDoc für Hover, Parameter-Hint und Vervollständigung (#654).
//
// Load liest den ///-Kommentar über einer Deklaration (TXmlDoc) und löst
// <inheritdoc/> auf: ohne cref über den überschriebenen Member im nächsten
// Vorfahren bzw. in implementierten Interfaces, bei Typen über den Vorfahrtyp;
// mit cref über das genannte Symbol. Eigene Abschnitte gehen vor, fehlende
// kommen vom Vorfahren (TXmlDoc.Inherit), auch über mehrere Stufen.
//
// ToJson gibt die Abschnitte strukturiert aus: je Abschnitt Art, Name und
// Teilstücke. Verweise (cref) tragen den Fundort des Ziels (name, unit, file,
// line, character), damit das Plugin sie wie die Typnamen der Deklaration
// anklickbar macht (#588). HintsJson gibt die Anzeige-Einstellungen "hints"
// des Projekts an das Plugin weiter (atlas.json vor den Plugin-Einstellungen).

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.DocLoader,
  Atlas.Common.Pascal.XmlDoc,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Liefert den Text einer Datei; False, wenn sie nicht lesbar ist.</summary>

  /// <summary>Einstellungen "hints" für das Dokument AUri (#654).</summary>
  TDocHintsProvider = reference to function(const AUri: string): THintSettings;

  /// <summary>Fundort eines cref (0-basiert, Position des Namens).</summary>
  TDocTarget = record
    Cref: string;
    Name: string;
    UnitName: string;
    FileName: string;
    Line: Integer;
    Character: Integer;
  end;

  TLspDocumentation = class
  public const
    /// <summary>Höchstens so viele Stufen inheritdoc hintereinander.</summary>
    cMaxInheritDepth = TDocLoader.cMaxInheritDepth;
  public type
    /// <summary>Liest und parst jede Datei einmal (#2426); für mehrere Load einer Anfrage (Überladungen der
    /// Parameterhilfe) gemeinsam nutzbar. Der Aufrufer gibt ihn frei.</summary>
    TLoader = TDocLoader;
  public
    /// <summary>Kommentar über ALine (0-basiert) in ALines. Ist ASymbol gesetzt (Found) und steht
    /// &lt;inheritdoc/&gt; im Kommentar, kommt die Doku des Vorfahren bzw. des cref-Ziels dazu; AReadText
    /// liest deren Dateien. Mit AAtBody kommt bei Methoden die Doku über dem Rumpf dazu (#2426): ohne eigene
    /// Doku an der Deklaration als Doku (BodyFile, BodyLine gesetzt), sonst als Anmerkung zur Umsetzung.</summary>
    class function Load(AResolver: TNameResolver; const ASymbol: TResolvedSymbol; const ALines: TArray<string>;
      ALine: Integer; const AReadText: TDocumentReadText; AAtBody: Boolean = True): TXmlDoc; overload; static;
    /// <summary>Wie oben mit dem gemeinsamen ALoader (nil = ohne Auflösung, nur der eigene Kommentar).</summary>
    class function Load(ALoader: TLoader; const ASymbol: TResolvedSymbol; const ALines: TArray<string>;
      ALine: Integer; AAtBody: Boolean): TXmlDoc; overload; static;
    /// <summary>Fundorte aller cref in ADoc (Verweise und Exceptions), von AFromUnit bzw. AContainer aus
    /// aufgelöst; nicht auflösbare fehlen.</summary>
    class function Targets(AResolver: TNameResolver; const AFromUnit: TUnitIndex; const AContainer: string;
      const ADoc: TXmlDoc): TArray<TDocTarget>; static;
    /// <summary>Abschnitte und Teilstücke als JSON; Verweise mit Eintrag in ATargets tragen ihren Fundort.</summary>
    class function ToJson(const ADoc: TXmlDoc; const ATargets: TArray<TDocTarget>): TJSONObject; static;
    /// <summary>Anzeige-Einstellungen für das Plugin: {"full": …, "maxLines": …} (#654).</summary>
    class function HintsJson(const AHints: THintSettings): TJSONObject; static;
    /// <summary>Liest AOwnFile aus AOwnText (Editorinhalt, auch ungespeichert), andere Dateien über
    /// AReadText.</summary>
    class function Reader(const AOwnFile, AOwnText: string; const AReadText: TDocumentReadText): TDocumentReadText; static;
    /// <summary>Text in Zeilen (CRLF, LF oder CR); wie TTextLines.SplitLines.</summary>
    class function SplitLines(const AText: string): TArray<string>; static;
  end;

implementation

uses
  Atlas.Text.Lines,
  Lsp.IdeUnits;

{ TLspDocumentation }

class function TLspDocumentation.Load(AResolver: TNameResolver; const ASymbol: TResolvedSymbol;
  const ALines: TArray<string>; ALine: Integer; const AReadText: TDocumentReadText; AAtBody: Boolean): TXmlDoc;
var
  mLoader: TLoader;
begin
  mLoader := nil;
  if AResolver <> nil then
  begin
    mLoader := TLoader.Create(AResolver, AReadText);
  end;
  try
    Result := Load(mLoader, ASymbol, ALines, ALine, AAtBody);
  finally
    mLoader.Free;
  end;
end;

class function TLspDocumentation.Load(ALoader: TLoader; const ASymbol: TResolvedSymbol;
  const ALines: TArray<string>; ALine: Integer; AAtBody: Boolean): TXmlDoc;
begin
  if ALoader = nil then
  begin
    Exit(TXmlDoc.Parse(TXmlDoc.CommentAbove(ALines, ALine)));
  end;
  Result := ALoader.Load(ASymbol, ALines, ALine, AAtBody);
end;

class function TLspDocumentation.Targets(AResolver: TNameResolver; const AFromUnit: TUnitIndex;
  const AContainer: string; const ADoc: TXmlDoc): TArray<TDocTarget>;
var
  mSeen: TDictionary<string, Boolean>;
  mSection: TXmlDocSection;
  mRun: TXmlDocRun;

  procedure Add(const ACref: string);
  var
    mSymbol: TResolvedSymbol;
    mTarget: TDocTarget;
  begin
    if (ACref = '') or mSeen.ContainsKey(ACref) then
    begin
      Exit;
    end;
    mSeen.Add(ACref, True);
    if not AResolver.LocateCref(AFromUnit, AContainer, ACref, mSymbol) then
    begin
      Exit;
    end;
    mTarget.Cref := ACref;
    mTarget.Name := mSymbol.Name;
    mTarget.UnitName := mSymbol.UnitName;
    mTarget.FileName := mSymbol.FileName;
    mTarget.Line := mSymbol.SelectionRange.StartPos.Line;
    mTarget.Character := mSymbol.SelectionRange.StartPos.Character;
    Result := Result + [mTarget];
  end;

begin
  Result := nil;
  if AResolver = nil then
  begin
    Exit;
  end;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mSection in ADoc.Sections do
    begin
      if mSection.Kind = TXmlDocSectionKind.Exception then
      begin
        Add(mSection.Name);
      end;
      for mRun in mSection.Runs do
      begin
        if mRun.Kind = TXmlDocRunKind.Ref then
        begin
          Add(mRun.Target);
        end;
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

class function TLspDocumentation.HintsJson(const AHints: THintSettings): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('expand', AHints.XmlDocExpand);
  Result.AddPair('maxLines', TJSONNumber.Create(AHints.XmlDocMaxLines));
  Result.AddPair('xmlDocAtBody', TJSONBool.Create(AHints.XmlDocAtBody));
end;

class function TLspDocumentation.Reader(const AOwnFile, AOwnText: string;
  const AReadText: TDocumentReadText): TDocumentReadText;
begin
  Result :=
    function(const AName: string; out AText: string): Boolean
    begin
      if SameText(AName, AOwnFile) then
      begin
        AText := AOwnText;
        Exit(True);
      end;
      Result := Assigned(AReadText) and AReadText(AName, AText);
    end;
end;

class function TLspDocumentation.SplitLines(const AText: string): TArray<string>;
begin
  Result := TTextLines.SplitLines(AText);
end;

function FindTarget(const ATargets: TArray<TDocTarget>; const ACref: string; out ATarget: TDocTarget): Boolean;
var
  mTarget: TDocTarget;
begin
  for mTarget in ATargets do
  begin
    if mTarget.Cref = ACref then
    begin
      ATarget := mTarget;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Name, Unit und Fundort; Ersatz-Units der IDE (atlas-ide:…) gibt es nicht als Datei: ohne Fundort,
/// also ohne Sprungziel.</summary>
procedure AddLocation(AObject: TJSONObject; const ATarget: TDocTarget);
begin
  AObject.AddPair('name', ATarget.Name);
  if ATarget.UnitName <> '' then
  begin
    AObject.AddPair('unit', ATarget.UnitName);
  end;
  if TIdeUnits.IsIdePath(ATarget.FileName) then
  begin
    Exit;
  end;
  AObject.AddPair('file', ATarget.FileName);
  AObject.AddPair('line', TJSONNumber.Create(ATarget.Line));
  AObject.AddPair('character', TJSONNumber.Create(ATarget.Character));
end;

/// <summary>Ein Teilstück als JSON; ein Verweis mit Eintrag in ATargets trägt seinen Fundort.</summary>
function RunJson(const ARun: TXmlDocRun; const ATargets: TArray<TDocTarget>): TJSONObject;
var
  mTarget: TDocTarget;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', TXmlDoc.RunKindName(ARun.Kind));
  if ARun.Text <> '' then
  begin
    Result.AddPair('text', ARun.Text);
  end;
  if ARun.Target <> '' then
  begin
    Result.AddPair('target', ARun.Target);
  end;
  if TXmlDocStyle.Bold in ARun.Styles then
  begin
    Result.AddPair('bold', TJSONTrue.Create);
  end;
  if TXmlDocStyle.Italic in ARun.Styles then
  begin
    Result.AddPair('italic', TJSONTrue.Create);
  end;
  if ARun.Level > 0 then
  begin
    Result.AddPair('level', TJSONNumber.Create(ARun.Level));
  end;
  if (ARun.Kind = TXmlDocRunKind.Ref) and FindTarget(ATargets, ARun.Target, mTarget) then
  begin
    AddLocation(Result, mTarget);
  end;
end;

/// <summary>Doku vom Rumpf (#2426): "origin" mit Datei und Zeile (1-basiert).</summary>
procedure AddOrigin(AResult: TJSONObject; const ADoc: TXmlDoc);
var
  mOrigin: TJSONObject;
begin
  if ADoc.BodyFile = '' then
  begin
    Exit;
  end;
  mOrigin := TJSONObject.Create;
  mOrigin.AddPair('file', ADoc.BodyFile);
  mOrigin.AddPair('line', TJSONNumber.Create(ADoc.BodyLine + 1));
  AResult.AddPair('origin', mOrigin);
end;

class function TLspDocumentation.ToJson(const ADoc: TXmlDoc; const ATargets: TArray<TDocTarget>): TJSONObject;
var
  mSections, mRuns: TJSONArray;
  mSection: TXmlDocSection;
  mRun: TXmlDocRun;
  mItem, mRefItem: TJSONObject;
  mTarget: TDocTarget;
begin
  Result := TJSONObject.Create;
  mSections := TJSONArray.Create;
  Result.AddPair('sections', mSections);
  for mSection in ADoc.Sections do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('kind', TXmlDoc.SectionName(mSection.Kind));
    if mSection.Name <> '' then
    begin
      mItem.AddPair('name', mSection.Name);
    end;
    if (mSection.Kind = TXmlDocSectionKind.Exception) and FindTarget(ATargets, mSection.Name, mTarget) then
    begin
      mRefItem := TJSONObject.Create;
      AddLocation(mRefItem, mTarget);
      mItem.AddPair('ref', mRefItem);
    end;
    mRuns := TJSONArray.Create;
    for mRun in mSection.Runs do
    begin
      mRuns.AddElement(RunJson(mRun, ATargets));
    end;
    mItem.AddPair('runs', mRuns);
    mSections.AddElement(mItem);
  end;
  AddOrigin(Result, ADoc);
end;

end.
