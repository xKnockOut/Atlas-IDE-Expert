unit Editing.PropertyCases;

// Fester Fall einer Eigenschaft als Regressionstest (#2629). Eine Eigenschaftsprüfung (Vorlage
// Atlas.Testing.Properties) meldet den verkleinerten Gegenfall; Atlas legt neben der Testmethode der Eigenschaft eine
// neue Methode an, die den Fall mit TProperty.Pin festhält und die Eigenschaft noch einmal nur mit ihm aufruft:
//   procedure TTestFormatter.FormatIsIdempotentPinned;
//   begin
//     TProperty.Pin<string>('unit A; var B: (*{*) Integer; end.');
//     FormatIsIdempotent;
//   end;
// Befehl atlas.server.propertyCase [uri, zeile, typ, fall]:
//   uri, zeile: die Testmethode der Eigenschaft in der Testunit (zeile 0-basiert, irgendwo in der Methode);
//   typ: Typname des Erzeugers wie in der Zeile ##atlas-property (type=); fall: der Fall als Pascal-Ausdruck (case=).
// Antwort: { uri, method, edit: WorkspaceEdit | null, reason }; ein Edit für die ganze Testunit (ein
// Rückgängig-Schritt).
// Wie die TestCase-Tabelle (#1879) liest der Befehl nur und läuft nebenläufig; den Text liefert die Shell.

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Ergebnis der Übernahme in den Text einer Testunit.</summary>
  TPropertyCasePlan = record
    NewText: string;
    /// <summary>Name der neuen Testmethode.</summary>
    Method: string;
    /// <summary>Warum es keine gibt; sonst ''.</summary>
    Reason: string;
  end;

  TPropertyCases = class
  public const
    cCommand = 'atlas.server.propertyCase';
    /// <summary>Hängt an den Namen der Eigenschaft: FormatIsIdempotentPinned.</summary>
    cMethodSuffix = 'Pinned';
    /// <summary>Längster Fall; Delphi lehnt Zeilen über 1023 Zeichen ab (F2069).</summary>
    cMaxCaseLength = 900;
  public
    /// <summary>Zeilen des Rumpfs: den Fall festhalten, dann die Eigenschaft aufrufen.</summary>
    class function BodyLines(const AMethod, ATypeName, ACase: string): TArray<string>; static;
    /// <summary>Übernimmt den Fall in die Testunit AText neben die Testmethode an ALine (0-basiert).</summary>
    class function Plan(const AText: string; ALine: Integer; const ATypeName, ACase: string): TPropertyCasePlan;
      static;
    class function Execute(const AArguments: TJSONArray; const AReadText: TDocumentReadText): TJSONValue; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.StrUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts,
  Editing.TestDrafts,
  Editing.TestUnits.Protocol;

{$SCOPEDENUMS ON}

type
  TPropertyCasesText = (NeedsArguments, NotReadable, NoTestMethod, NoCase, TooLong, AlreadyPinned);

const
  cTexts: array[TPropertyCasesText] of TAtlasText = (
    (De: '%s braucht URI, Zeile, Typ und Fall'; En: '%s needs a URI, a line, a type and a case'),
    (De: '%s ist nicht lesbar'; En: '%s cannot be read'),
    (De: 'An dieser Stelle steht keine Testmethode ohne Parameter';
     En: 'There is no test method without parameters here'),
    (De: 'Typ oder Fall fehlen, oder der Fall enthält einen Zeilenumbruch';
     En: 'The type or the case is missing, or the case contains a line break'),
    (De: 'Der Fall ist mit über %d Zeichen zu lang für eine Zeile des Quelltexts';
     En: 'The case is too long for a source line (over %d characters)'),
    (De: 'Dieser Fall ist in der Testunit schon festgehalten (%s)';
     En: 'This case is already pinned in the test unit (%s)'));

{$SCOPEDENUMS OFF}

/// <summary>Index der Unit AText.</summary>
function UnitIndexOf(const AText: string): TUnitIndex;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := TIndexExtractor.Extract(mTree, '');
  finally
    mTree.Free;
  end;
end;

/// <summary>Die Testmethode an ALine: eine Methode ohne Parameter einer Klasse.</summary>
function PropertyMethodAt(const AText: string; ALine: Integer; out AMethod: TIndexSymbol): Boolean;
begin
  Result := TTestDrafts.RoutineAt(UnitIndexOf(AText), ALine, AMethod) and (AMethod.Kind = TIndexSymbolKind.Method) and
    (Length(AMethod.ParamTypes) = 0);
end;

{ TPropertyCases }

class function TPropertyCases.BodyLines(const AMethod, ATypeName, ACase: string): TArray<string>;
begin
  Result := TArray<string>.Create('TProperty.Pin<' + ATypeName + '>(' + ACase + ');', AMethod + ';');
end;

class function TPropertyCases.Plan(const AText: string; ALine: Integer; const ATypeName, ACase: string):
  TPropertyCasePlan;
var
  mMethod: TIndexSymbol;
  mDraft: TTestDraft;
  mPinned: string;
begin
  Result := Default(TPropertyCasePlan);
  if (Trim(ATypeName) = '') or (Trim(ACase) = '') or ContainsStr(ACase, #10) or ContainsStr(ACase, #13) then
  begin
    Result.Reason := cTexts[TPropertyCasesText.NoCase].Text;
  end
  else if Length(ACase) > cMaxCaseLength then
  begin
    Result.Reason := cTexts[TPropertyCasesText.TooLong].Fmt([cMaxCaseLength]);
  end
  else if not PropertyMethodAt(AText, ALine, mMethod) then
  begin
    Result.Reason := cTexts[TPropertyCasesText.NoTestMethod].Text;
  end
  else
  begin
    mPinned := BodyLines(mMethod.Name, ATypeName, ACase)[0];
    if ContainsStr(AText, mPinned) then
    begin
      Result.Reason := cTexts[TPropertyCasesText.AlreadyPinned].Fmt([mMethod.Name]);
      Exit;
    end;
    mDraft := Default(TTestDraft);
    mDraft.Fixture := mMethod.Container;
    mDraft.TestName := mMethod.Name + cMethodSuffix;
    mDraft.Body := BodyLines(mMethod.Name, ATypeName, ACase);
    if not TTestDrafts.AddToTestUnit(AText, mDraft, False, Result.NewText, Result.Method, Result.Reason) then
    begin
      Result.NewText := '';
    end;
  end;
end;

/// <summary>Antwort: das Edit nur, wenn es einen Plan gibt.</summary>
function AnswerJson(const AUri, AText: string; const APlan: TPropertyCasePlan): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('uri', AUri);
  Result.AddPair('method', APlan.Method);
  if (APlan.Reason = '') and (APlan.NewText <> '') then
  begin
    Result.AddPair('edit', TTestUnitsProtocol.ChangeEditOf(TDocumentUris.ToPath(AUri), AText, APlan.NewText));
  end
  else
  begin
    Result.AddPair('edit', TJSONNull.Create);
  end;
  Result.AddPair('reason', APlan.Reason);
end;

class function TPropertyCases.Execute(const AArguments: TJSONArray; const AReadText: TDocumentReadText): TJSONValue;
var
  mUri, mText: string;
begin
  if (AArguments = nil) or (AArguments.Count < 4) or not (AArguments.Items[0] is TJSONString) or
    not (AArguments.Items[1] is TJSONNumber) or not (AArguments.Items[2] is TJSONString) or
    not (AArguments.Items[3] is TJSONString) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TPropertyCasesText.NeedsArguments].Fmt([cCommand]));
  end;
  mUri := AArguments.Items[0].Value;
  if not AReadText(mUri, mText) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TPropertyCasesText.NotReadable].Fmt([mUri]));
  end;
  Result := AnswerJson(mUri, mText, Plan(mText, TJSONNumber(AArguments.Items[1]).AsInt, AArguments.Items[2].Value,
    AArguments.Items[3].Value));
end;

initialization
  TAtlasTextTables.Add('Editing.PropertyCases', cTexts);

end.
