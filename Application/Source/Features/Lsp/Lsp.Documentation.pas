/// <summary>XMLDoc für Hover, Parameterhilfe und Vervollständigung (#654): liest den ///-Kommentar über einer
/// Deklaration und löst inheritdoc über Vorfahren und Schnittstellen auf.</summary>
/// <remarks>
/// XMLDoc für Hover, Parameter-Hint und Vervollständigung (#654).
///
/// Load liest den ///-Kommentar über einer Deklaration (TXmlDoc) und löst
/// &lt;inheritdoc/&gt; auf: ohne cref über den überschriebenen Member im nächsten
/// Vorfahren bzw. in implementierten Interfaces, bei Typen über den Vorfahrtyp;
/// mit cref über das genannte Symbol. Eigene Abschnitte gehen vor, fehlende
/// kommen vom Vorfahren (TXmlDoc.Inherit), auch über mehrere Stufen.
///
/// ToJson gibt die Abschnitte strukturiert aus: je Abschnitt Art, Name und
/// Teilstücke. Verweise (cref) tragen den Fundort des Ziels (name, unit, file,
/// line, character), damit das Plugin sie wie die Typnamen der Deklaration
/// anklickbar macht (#588). HintsJson gibt die Anzeige-Einstellungen "hints"
/// des Projekts an das Plugin weiter (atlas.json vor den Plugin-Einstellungen).</remarks>
unit Lsp.Documentation;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.DocLoader,
  Atlas.Common.Semantics.DocJson,
  Atlas.Common.Pascal.XmlDoc,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Semantics.Hints.Settings;

type
  /// <summary>Liefert den Text einer Datei; False, wenn sie nicht lesbar ist.</summary>

  /// <summary>Einstellungen "hints" für das Dokument AUri (#654).</summary>
  TDocHintsProvider = reference to function(const AUri: string): THintSettings;

  /// <summary>Fundort eines cref (0-basiert, Position des Namens).</summary>
  TDocTarget = Atlas.Common.Semantics.DocJson.TDocTarget;

  TLspDocumentation = class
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
  Atlas.Text.PathKeys,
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
begin
  Result := TDocJson.Targets(AResolver, AFromUnit, AContainer, ADoc);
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
      if TPathKeys.Same(AName, AOwnFile) then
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

class function TLspDocumentation.ToJson(const ADoc: TXmlDoc; const ATargets: TArray<TDocTarget>): TJSONObject;
var
  mTargets: TArray<TDocTarget>;
  mIndex: Integer;
begin
  // Ersatz-Units der IDE (atlas-ide:…) gibt es nicht als Datei: ohne Fundort, also ohne Sprungziel.
  mTargets := Copy(ATargets);
  for mIndex := 0 to High(mTargets) do
  begin
    if TIdeUnits.IsIdePath(mTargets[mIndex].FileName) then
    begin
      mTargets[mIndex].FileName := '';
    end;
  end;
  Result := TDocJson.ToJson(ADoc, mTargets);
end;

end.
