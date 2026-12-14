unit Editing.InvertBoolean.Protocol;

// „Boolean umkehren“ über das Protokoll (#715):
//   - Code-Aktion „Bedeutung umkehren (X → Y)“ auf einer Boolean-Variablen,
//     einem Feld, einer Konstanten, einer Property, einem Parameter oder einer
//     Boolean-Funktion des Projekts, nur mit refactoring.invertBoolean. Sie
//     trägt den Client-Befehl atlas.invertBoolean mit [uri, position,
//     vorgeschlagener Name]; das Plugin fragt den Namen nach.
//   - Befehl atlas.server.invertBoolean [uri, position, neuer Name]:
//     WorkspaceEdit mit Änderungsanmerkung (needsConfirmation) für die
//     Vorschau, dazu Warnungen.
// Welche Stellen dazugehören:
//   - Variable, Feld, Konstante: alle Verweise samt Deklaration. Felder und
//     globale Variablen starten mit False; die umgekehrten bekommen True
//     (Konstruktoren der Klasse bzw. Startwert), sonst eine Warnung.
//   - Funktion: alle Köpfe samt Überschreibungen und Interfaces (wie „Signatur
//     ändern“), ihre Rümpfe liefern das Gegenteil, Aufrufe werden verneint.
//   - Parameter: in allen Köpfen der Routine und ihren Rümpfen; Aufrufer
//     übergeben den verneinten Wert, ein Standardwert wird umgedreht.
//   - Property: Verweise, das gelesene Feld bzw. der Getter, der Setter
//     (umbenannt, sein Wertparameter umgekehrt, Aufrufer übergeben den
//     verneinten Wert) und ein default; ist sie published, mit
//     refactoring.invertBooleanIncludeDfm auch die Formulare der Klasse und
//     ihrer Nachfahren.
// Felder und Getter, die eine Property liest oder schreibt, kehrt nur die
// Property selbst um. Zeichenketten mit dem alten Namen (RTTI, FindComponent)
// und gebundene Ereignisse melden Warnungen.
//
// Teile (#3096): .Target findet das Symbol, .Places und .Plan sammeln die Stellen, .Shared hält Texte
// und Hilfen.

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.References;

type
  TInvertBooleanContext = record
    Index: ISymbolIndex;
    /// <summary>Dateien des Projekts für Referenzen, Formulare und Zeichenketten.</summary>
    Files: TArray<string>;
    ReadText: TReferenceReadText;
    /// <summary>Eigene Gegensatzpaare "A=B".</summary>
    Antonyms: TArray<string>;
    Prefix: string;
    IncludeDfm: Boolean;
    /// <summary>Neuer Name (nur für Execute).</summary>
    NewName: string;
  end;

  TInvertBooleanProtocol = class
  public const
    cClientCommand = 'atlas.invertBoolean';
    cApplyCommand = 'atlas.server.invertBoolean';
    cKind = 'refactor.rewrite';
    cAnnotationId = 'invertBoolean';
  public
    /// <summary>Steht an APosition ein umkehrbares Boolean-Symbol des Projekts? ASymbol ist dann aufgelöst.</summary>
    class function Target(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string;
      const APosition: TTextPosition; const AFiles: TArray<string>; out ASymbol: TResolvedSymbol): Boolean; static;
    /// <summary>Die Code-Aktion an APosition oder nil; ob sie eingeschaltet ist, prüft der Aufrufer. Der
    /// Aufrufer übernimmt die Objekte.</summary>
    class function Actions(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AUri: string;
      const APosition: TTextPosition; const AContext: TInvertBooleanContext): TArray<TJSONObject>; static;
    /// <summary>{"edit": WorkspaceEdit, "warnings": [...], "places": n, "files": n}; EJsonRpcError, wenn dort
    /// nichts umkehrbar ist, AContext.NewName ungültig ist oder das Ergebnis nicht parst. Der Aufrufer übernimmt
    /// das Objekt.</summary>
    class function Execute(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
      const APosition: TTextPosition; const AContext: TInvertBooleanContext): TJSONObject; static;
    /// <summary>var, out oder '' für Parameter AIndex (ab 0) laut Kopf ASignature.</summary>
    class function ParameterModifier(const ASignature: string; AIndex: Integer): string; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Positions,
  Editing.InvertBoolean,
  Atlas.Common.Pascal.Lexer,
  Editing.InvertBoolean.Protocol.Target,
  Editing.InvertBoolean.Protocol.Shared,
  Editing.InvertBoolean.Protocol.Plan;

{ TInvertBooleanProtocol }

class function TInvertBooleanProtocol.Actions(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName,
  AUri: string; const APosition: TTextPosition; const AContext: TInvertBooleanContext): TArray<TJSONObject>;
var
  mSymbol: TResolvedSymbol;
  mSuggested, mTitle: string;
  mArguments: TJSONArray;
  mCommand, mAction: TJSONObject;
begin
  Result := nil;
  if not Target(AResolver, ATree, AFileName, APosition, AContext.Files, mSymbol) then
  begin
    Exit;
  end;
  mSuggested := TInvertBoolean.Suggest(mSymbol.Name, AContext.Antonyms, AContext.Prefix);
  mTitle := cTexts[TInvertBooleanProtocolText.InvertMeaning].Fmt([mSymbol.Name, mSuggested]);
  mArguments := TJSONArray.Create;
  mArguments.Add(AUri);
  mArguments.AddElement(TLspPositions.PositionToJson(APosition));
  mArguments.Add(mSuggested);
  mCommand := TJSONObject.Create;
  mCommand.AddPair('title', mTitle);
  mCommand.AddPair('command', cClientCommand);
  mCommand.AddPair('arguments', mArguments);
  mAction := TJSONObject.Create;
  mAction.AddPair('title', mTitle);
  mAction.AddPair('kind', cKind);
  mAction.AddPair('command', mCommand);
  Result := [mAction];
end;

class function TInvertBooleanProtocol.Target(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string;
  const APosition: TTextPosition; const AFiles: TArray<string>; out ASymbol: TResolvedSymbol): Boolean;
begin
  Result := False;
  ASymbol := Default(TResolvedSymbol);
  if (AResolver = nil) or (ATree = nil) then
  begin
    Exit;
  end;
  ASymbol := ResolveAt(AResolver, ATree, AFileName, APosition);
  if not IsInvertible(ASymbol) then
  begin
    Exit;
  end;
  // Nur, was im Projekt steht: RTL und VCL (TControl.Visible) bleiben.
  Result := (ASymbol.Kind = TResolvedKind.Local) or SameText(ASymbol.FileName, AFileName) or
    (IndexText(ASymbol.FileName, AFiles) >= 0);
end;

class function TInvertBooleanProtocol.ParameterModifier(const ASignature: string; AIndex: Integer): string;
begin
  Result := ParameterModifierOf(ASignature, AIndex);
end;

/// <summary>Antwort von Execute: WorkspaceEdit mit Änderungsanmerkung, Warnungen und Zahlen.</summary>
function Answer(AChanges: TJSONArray; const ADescription: string; const AWarnings: TArray<string>;
  APlaces, AFiles: Integer): TJSONObject;
var
  mAnnotation, mAnnotations, mEdit: TJSONObject;
  mWarnings: TJSONArray;
  mWarning: string;
begin
  mAnnotation := TJSONObject.Create;
  mAnnotation.AddPair('label', cTexts[TInvertBooleanProtocolText.InvertBoolean].Text);
  mAnnotation.AddPair('needsConfirmation', TJSONBool.Create(True));
  mAnnotation.AddPair('description', ADescription);
  mAnnotations := TJSONObject.Create;
  mAnnotations.AddPair(TInvertBooleanProtocol.cAnnotationId, mAnnotation);
  mEdit := TJSONObject.Create;
  mEdit.AddPair('documentChanges', AChanges);
  mEdit.AddPair('changeAnnotations', mAnnotations);
  mWarnings := TJSONArray.Create;
  for mWarning in AWarnings do
  begin
    mWarnings.Add(mWarning);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('edit', mEdit);
  Result.AddPair('warnings', mWarnings);
  Result.AddPair('places', TJSONNumber.Create(APlaces));
  Result.AddPair('files', TJSONNumber.Create(AFiles));
end;

class function TInvertBooleanProtocol.Execute(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName,
  AText: string; const APosition: TTextPosition; const AContext: TInvertBooleanContext): TJSONObject;
var
  mSymbol: TResolvedSymbol;
  mPlan: TInvertPlan;
  mChanges: TJSONArray;
  mPlaces, mFiles: Integer;
  mWarnings: TArray<string>;
begin
  if not TPascalLexer.IsIdentifierName(AContext.NewName) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TInvertBooleanProtocolText.IsNotAValidIdentifier].Fmt([AContext.NewName]));
  end;
  if not Target(AResolver, ATree, AFileName, APosition, AContext.Files, mSymbol) then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.ThereIsNoBooleanOf].Text);
  end;
  if SameText(AContext.NewName, mSymbol.Name) then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.TheNewNameIsThe].Text);
  end;
  mPlan := TInvertPlan.Create(AResolver, ATree, AFileName, AText, AContext);
  try
    mPlan.Apply(mSymbol, AContext.NewName);
    mChanges := mPlan.DocumentChanges(mPlaces, mFiles);
    mWarnings := mPlan.Warnings;
  finally
    mPlan.Free;
  end;
  Result := Answer(mChanges, cTexts[TInvertBooleanProtocolText.PlacesInFiles].Fmt([mSymbol.Name, AContext.NewName, mPlaces,
    mFiles]), mWarnings, mPlaces, mFiles);
end;


end.
