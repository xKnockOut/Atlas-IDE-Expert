/// <summary>„Boolean umkehren“ über das Protokoll: Texte, Quelldateien und kleine Hilfen für Ziel, Stellen und
/// Plan.</summary>
/// <remarks>
/// „Boolean umkehren“ über das Protokoll (#715): Texte, Quelldateien und kleine Hilfen, die Ziel,
/// Stellen und Plan gemeinsam brauchen (#3096: aus Editing.Internals.InvertBoolean.Protocol gelöst; #3901: auch
/// TInvertBooleanContext, damit die Teile die Fassade nicht einbinden).</remarks>
unit Editing.Internals.InvertBoolean.Protocol.Shared;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.References;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TInvertBooleanProtocolText = (IsAnAccessorOfA, CannotBeRead, IsAnAccessorOfThe, StartsWithFalsePleaseSet,
    HasNoConstructorInStarts, StartsWithFalsePleaseDeclare, IsAnAccessorOfA2, IsAnAccessorOfThe2, IsBoundToAnEvent,
    TheRoutineForTheParameter, IsBoundToAnEvent2, TheParameterIsNotIn, IsAParameterTheCaller,
    TheDeclarationOfIsMissing, IsPublishedFormsStillStore, IsPublishedFormsOutsideThe, IsStoredAsBinaryAnd,
    StringRTTIOrStreamingStays, AfterTheChangeNoLonger, IsNotAValidIdentifier, ThereIsNoBooleanOf, TheNewNameIsThe,
    PlacesInFiles, Line, InvertMeaning, InvertBoolean, Line2);

const
  cTexts: array[TInvertBooleanProtocolText] of TAtlasText = (
    (De: '%s: %s ist Zugriff einer Property. Bitte die Property umkehren.';
     En: '%s: %s is an accessor of a property. Please invert the property.'),
    (De: '%s lässt sich nicht lesen.'; En: '%s cannot be read.'),
    (De: '%s ist Zugriff der Property %s. Bitte die Property umkehren.';
     En: '%s is an accessor of the property %s. Please invert the property.'),
    (De: '%s: %s beginnt mit False; bitte %s := True setzen, wo der Wert entsteht.';
     En: '%s: %s starts with False; please set %s := True where the value is created.'),
    (De: '%s hat keinen Konstruktor in %s: %s beginnt mit False; bitte im Konstruktor %s := True setzen.';
     En: '%s has no constructor in %s: %s starts with False; please set %s := True in the constructor.'),
    (De: '%s: %s beginnt mit False; bitte als %s: Boolean = True deklarieren.';
     En: '%s: %s starts with False; please declare it as %s: Boolean = True.'),
    (De: '%s ist Zugriffsmethode einer Property (%s). Bitte die Property umkehren.';
     En: '%s is an accessor of a property (%s). Please invert the property.'),
    (De: '%s ist Zugriffsmethode der Property %s. Bitte die Property umkehren.';
     En: '%s is an accessor of the property %s. Please invert the property.'),
    (De: '%s ist an ein Ereignis gebunden (%s).'; En: '%s is bound to an event (%s).'),
    (De: 'Zum Parameter %s fehlt die Routine.'; En: 'The routine for the parameter %s is missing.'),
    (De: '%s ist an ein Ereignis gebunden (%s); seine Parameter liegen fest.';
     En: '%s is bound to an event (%s); its parameters are fixed.'),
    (De: 'Der Parameter %s steht nicht im Kopf von %s.'; En: 'The parameter %s is not in the header of %s.'),
    (De: '%s ist ein %s-Parameter: Der Aufrufer bekäme den umgekehrten Wert zurück.';
     En: '%s is a %s parameter: the caller would get the inverted value back.'),
    (De: 'Die Deklaration von %s fehlt.'; En: 'The declaration of %s is missing.'),
    (De: '%s ist published: Formulare speichern noch %s (Formulare einbeziehen ist abgeschaltet).';
     En: '%s is published: forms still store %s (including forms is switched off).'),
    (De: '%s ist published: Formulare außerhalb des Projekts und gespeicherte Einstellungen behalten den alten Namen.';
     En: '%s is published: forms outside the project and saved settings keep the old name.'),
    (De: '%s ist binär gespeichert und bleibt; bitte in Textform umwandeln.';
     En: '%s is stored as binary and stays; please convert it to text form.'),
    (De: '%s: Zeichenkette %s (RTTI oder Streaming?) bleibt, bitte prüfen.';
     En: '%s: string %s (RTTI or streaming?) stays, please check.'),
    (De: 'Nach der Änderung parst %s nicht mehr fehlerfrei (Zeile %d: %s).';
     En: 'After the change %s no longer parses without errors (line %d: %s).'),
    (De: '"%s" ist kein gültiger Bezeichner.'; En: '"%s" is not a valid identifier.'),
    (De: 'Hier steht kein Boolean des Projekts.'; En: 'There is no Boolean of the project here.'),
    (De: 'Der neue Name ist der alte.'; En: 'The new name is the old one.'),
    (De: '%s → %s: %d Stellen in %d Dateien'; En: '%s → %s: %d places in %d files'),
    (De: '%s, Zeile %d'; En: '%s, line %d'),
    (De: 'Bedeutung umkehren (%s → %s)'; En: 'Invert meaning (%s → %s)'),
    (De: 'Boolean umkehren'; En: 'Invert Boolean'),
    (De: '%s, Zeile %d: %s'; En: '%s, line %d: %s'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Kennung der Änderungsanmerkung (TInvertBooleanProtocol.cAnnotationId).</summary>
  cInvertBooleanAnnotationId = 'invertBoolean';
  cFormExtensions: array[0..1] of string = ('.dfm', '.fmx');

type
  /// <summary>Eingaben für Aktionen und Ausführung (#3901: aus Editing.Internals.InvertBoolean.Protocol gelöst).</summary>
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

/// <summary>Fehler „Anfrage gescheitert“ mit AMessage; der Aufrufer löst ihn aus.</summary>
function Fail(const AMessage: string): EJsonRpcError;

/// <summary>Ortsangabe „Datei, Zeile“ für Meldungen, Zeile 1-basiert.</summary>
function Where(const AFileName: string; const APosition: TTextPosition): string;

/// <summary>var, out oder '' für Parameter AIndex (ab 0) laut Kopf ASignature
/// (TInvertBooleanProtocol.ParameterModifier).</summary>
function ParameterModifierOf(const ASignature: string; AIndex: Integer): string;

implementation

uses
  System.SysUtils,
  System.StrUtils;

/// <summary>Text zwischen der ersten "(" und ihrer passenden ")"; False ohne Parameterliste.</summary>
function ParameterList(const ASignature: string; out AList: string): Boolean;
var
  mOpen, mDepth, mIndex: Integer;
begin
  AList := '';
  mOpen := Pos('(', ASignature);
  mDepth := 0;
  if mOpen = 0 then
  begin
    Exit(False);
  end;
  for mIndex := mOpen to Length(ASignature) do
  begin
    if ASignature[mIndex] = '(' then
    begin
      Inc(mDepth);
    end
    else if ASignature[mIndex] = ')' then
    begin
      Dec(mDepth);
    end;
    if mDepth = 0 then
    begin
      AList := Copy(ASignature, mOpen + 1, mIndex - mOpen - 1);
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Modifier (var, out, const, constref; sonst '') eines Parameterabschnitts "var A, B: T" und in ANames
/// die Namen davor.</summary>
function SplitModifier(const APart: string; out ANames: string): string;
begin
  ANames := Trim(APart);
  // Attribute wie [ref] vorn weglassen.
  while StartsStr('[', ANames) and (Pos(']', ANames) > 0) do
  begin
    ANames := Trim(Copy(ANames, Pos(']', ANames) + 1, MaxInt));
  end;
  Result := LowerCase(Copy(ANames, 1, Pos(' ', ANames + ' ') - 1));
  if MatchStr(Result, ['var', 'out', 'const', 'constref']) then
  begin
    ANames := Trim(Copy(ANames, Length(Result) + 1, MaxInt));
  end
  else
  begin
    Result := '';
  end;
  if Pos(':', ANames) > 0 then
  begin
    ANames := Copy(ANames, 1, Pos(':', ANames) - 1);
  end;
end;

function ParameterModifierOf(const ASignature: string; AIndex: Integer): string;
var
  mList, mPart, mNames, mModifier: string;
  mCount: Integer;
begin
  Result := '';
  if not ParameterList(ASignature, mList) then
  begin
    Exit;
  end;
  mCount := 0;
  for mPart in mList.Split([';']) do
  begin
    mModifier := SplitModifier(mPart, mNames);
    Inc(mCount, Length(mNames.Split([','])));
    if AIndex < mCount then
    begin
      if MatchStr(mModifier, ['var', 'out']) then
      begin
        Result := mModifier;
      end;
      Exit;
    end;
  end;
end;

function Fail(const AMessage: string): EJsonRpcError;
begin
  Result := EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, AMessage);
end;

function Where(const AFileName: string; const APosition: TTextPosition): string;
begin
  Result := cTexts[TInvertBooleanProtocolText.Line].Fmt([ExtractFileName(AFileName), APosition.Line + 1]);
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.InvertBoolean.Protocol', cTexts);

end.
