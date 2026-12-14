unit Editing.PropertyFromAccessors;

// Property aus Getter und Setter (#682), Gegenstück zu #467: Hat eine Klasse
// Zugriffsmethoden ohne passende Property, legt Atlas die Property an.
//   - Getter: Funktion mit Präfix (Get, Is und Has nur mit Ergebnis Boolean,
//     eigene Präfixe), ohne Parameter oder nur mit Indexparametern. Setter:
//     Prozedur mit Präfix (Set, eigene Präfixe), Wertparameter ohne oder mit
//     const als letzter Parameter, davor dieselben Indexparameter. var- und
//     out-Parameter, Standardwerte, Klassenmethoden und überladene Namen
//     zählen nicht: Delphi nimmt sie nicht als Zugriffsmethoden.
//   - Getter und Setter gehören zusammen, wenn Name ohne Präfix, Typ und
//     Indexparameter übereinstimmen; sonst entsteht die Property nur aus dem
//     Getter. Indizierte Properties heißen in der Mehrzahl (GetItem →
//     Items), ist der Name vergeben, wie der Getter ohne Präfix.
//   - Keine Property, wenn die Klasse den Namen schon hat oder eine andere
//     Property die Zugriffsmethode schon benutzt.
//   - read FX statt read GetX, wenn der Getter nur "Result := FX;" enthält
//     und das Feld FX denselben Typ hat.
//   - Abschnitt: der sichtbarsten Zugriffsmethode, auf Wunsch mindestens
//     public bzw. published. Die Property kommt ans Ende des letzten solchen
//     Abschnitts, der hinter den Zugriffsmethoden endet; sonst in einen neuen
//     Abschnitt vor "end" (Delphi verlangt die Methoden davor).
//   - Verbergen: Zugriffsmethoden, die der Aufrufer freigibt, wandern in einen
//     private- bzw. protected-Abschnitt vor der Property (nicht virtuelle,
//     abstrakte, überschriebene oder message-Methoden).
//   - Aufrufe: UseOf ordnet eine Verwendung ein, CallEdit stellt sie um
//     (X.GetCaption → X.Caption, X.SetCaption(V) → X.Caption := V,
//     X.GetItem(I) → X.Items[I]). Die Suche über das Projekt und die
//     Typprüfung bei unklaren Fällen macht Editing.PropertyFromAccessors.Protocol.
//   - Teile (#3096): .Reader liest die Klassen, .Writer schreibt die Änderungen, .Calls stellt Aufrufe um.

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  {$SCOPEDENUMS ON}
  /// <summary>Sichtbarkeit eines Klassenabschnitts, aufsteigend.</summary>
  TMemberSection = (Private_, Protected_, Public_, Published_);
  /// <summary>Abschnitt der neuen Property: wie die sichtbarste Zugriffsmethode oder mindestens public bzw.
  /// published.</summary>
  TPropertySectionChoice = (Accessor, Public_, Published_);
  /// <summary>Zugriffsmethoden nach dem Anlegen verbergen: nie, nach private oder nach protected.</summary>
  TAccessorHiding = (Off, Private_, Protected_);
  /// <summary>Aufrufe umstellen: nachfragen (zwei Aktionen), immer oder nie.</summary>
  TReplaceCalls = (Ask, Always, Never);
  /// <summary>Verwendung einer Zugriffsmethode: Aufruf (umstellbar), Methodenzeiger (bleibt), unklar (Typ des
  /// Ziels entscheidet), bleibt (Property-Klausel, inherited, Anweisung ohne Wert).</summary>
  TAccessorUse = (Call, Pointer_, Unclear, Keep);
  {$SCOPEDENUMS OFF}

  TPropertyFromAccessorsOptions = record
    /// <summary>Präfixe der Zugriffsmethoden; Is und Has nur für Boolean-Getter, Set nur für Setter, Get nur für
    /// Getter.</summary>
    Prefixes: TArray<string>;
    Section: TPropertySectionChoice;
    Hiding: TAccessorHiding;
    class function Default: TPropertyFromAccessorsOptions; static;
    /// <summary>Aus den Werten der Einstellungen (accessor/public/published, off/private/protected); unbekannte
    /// Werte wie Default.</summary>
    class function FromNames(const APrefixes: TArray<string>; const ASection, AHiding: string):
      TPropertyFromAccessorsOptions; static;
  end;

  TAccessorMethod = record
    Name: string;
    /// <summary>Position des Namens in der Deklaration; Line -1 ohne Methode.</summary>
    NamePos: TTextPosition;
    /// <summary>Erste Zeile (samt Doku-Kommentaren direkt darüber) und letzte Zeile der Deklaration.</summary>
    FirstLine: Integer;
    LastLine: Integer;
    Section: TMemberSection;
    /// <summary>virtual, dynamic, override, abstract, reintroduce oder message: bleibt in ihrem Abschnitt.</summary>
    Virtual_: Boolean;
    function Exists: Boolean;
  end;

  TAccessorProperty = record
    ClassName: string;
    /// <summary>Zeile der Klassen-Kopfzeile.</summary>
    ClassLine: Integer;
    Name: string;
    TypeName: string;
    /// <summary>Indexparameter ohne Klammern ("AIndex: Integer"); '' ohne.</summary>
    IndexParameters: string;
    IndexCount: Integer;
    Getter: TAccessorMethod;
    Setter: TAccessorMethod;
    /// <summary>Feld für "read", wenn der Getter es nur liefert; sonst ''.</summary>
    ReadField: string;
    function IsIndexed: Boolean;
    /// <summary>"property Caption: string read GetCaption write SetCaption;"</summary>
    function Declaration: string;
    /// <summary>Abschnitt der Property nach AChoice.</summary>
    function Section(AChoice: TPropertySectionChoice): TMemberSection;
  end;

  TPropertyFromAccessors = class
  public
    /// <summary>Alle fehlenden Properties der Klassen in ATree.</summary>
    class function Find(ATree: TSyntaxTree; const AText: string;
      const AOptions: TPropertyFromAccessorsOptions): TArray<TAccessorProperty>; static;
    /// <summary>Auf der Deklaration einer Zugriffsmethode deren Property, auf der Kopfzeile einer Klasse alle
    /// fehlenden (AWholeClass True); sonst leer.</summary>
    class function At(ATree: TSyntaxTree; const AText: string; ALine: Integer;
      const AOptions: TPropertyFromAccessorsOptions; out AWholeClass: Boolean): TArray<TAccessorProperty>; static;
    /// <summary>Darf AMethod nach AOptions.Hiding wandern (weniger sichtbar als jetzt, nicht virtuell)?</summary>
    class function CanHide(const AMethod: TAccessorMethod; const AOptions: TPropertyFromAccessorsOptions): Boolean;
      static;
    /// <summary>Änderungen in der Datei der Klasse: Properties anlegen, Zugriffsmethoden aus AHidden (Namen)
    /// verbergen.</summary>
    class function Edits(ATree: TSyntaxTree; const AText: string; const AProperties: TArray<TAccessorProperty>;
      const AHidden: TArray<string>; const AOptions: TPropertyFromAccessorsOptions): TArray<TTextEdit>; static;
    /// <summary>Verwendung des Bezeichners ANameToken (Getter bzw. Setter).</summary>
    class function UseOf(const ATokens: TArray<TPascalToken>; ANameToken: Integer; AIsGetter: Boolean):
      TAccessorUse; static;
    /// <summary>Token vor einem unklaren Getter: das Ziel der Zuweisung bzw. der Name des Aufrufs, dem er als
    /// Argument dient; AArgument ist dann dessen Stelle (ab 0), sonst -1. -1, wenn es keins gibt.</summary>
    class function UnclearTarget(const ATokens: TArray<TPascalToken>; ANameToken: Integer;
      out AArgument: Integer): Integer; static;
    /// <summary>Aufruf bei ANameToken auf die Property umstellen; False, wenn die Zahl der Argumente nicht passt.
    /// Die Änderungen lassen die Argumente selbst aus, damit Aufrufe darin eigene Änderungen bekommen können.
    /// </summary>
    class function CallEdit(const ATokens: TArray<TPascalToken>; ANameToken: Integer;
      const AProperty: TAccessorProperty; AIsGetter: Boolean; out AEdits: TArray<TTextEdit>): Boolean; static;
    /// <summary>Steht ANameToken im Kopf einer Routine (Deklaration oder Implementierung)?</summary>
    class function IsHeaderName(const ATokens: TArray<TPascalToken>; ANameToken: Integer): Boolean; static;
    /// <summary>private, protected, public, published.</summary>
    class function SectionName(ASection: TMemberSection): string; static;
    /// <summary>Mehrzahl eines Namens: Item → Items, Entry → Entries, Box → Boxes.</summary>
    class function Plural(const AName: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Editing.PropertyFromAccessors.Calls,
  Editing.PropertyFromAccessors.Reader,
  Editing.PropertyFromAccessors.Writer;

{ TPropertyFromAccessorsOptions }

class function TPropertyFromAccessorsOptions.Default: TPropertyFromAccessorsOptions;
begin
  Result.Prefixes := ['Get', 'Set', 'Is', 'Has'];
  Result.Section := TPropertySectionChoice.Accessor;
  Result.Hiding := TAccessorHiding.Off;
end;

class function TPropertyFromAccessorsOptions.FromNames(const APrefixes: TArray<string>; const ASection,
  AHiding: string): TPropertyFromAccessorsOptions;
begin
  Result := Default;
  Result.Prefixes := APrefixes;
  if SameText(ASection, 'public') then
  begin
    Result.Section := TPropertySectionChoice.Public_;
  end
  else if SameText(ASection, 'published') then
  begin
    Result.Section := TPropertySectionChoice.Published_;
  end;
  if SameText(AHiding, 'private') then
  begin
    Result.Hiding := TAccessorHiding.Private_;
  end
  else if SameText(AHiding, 'protected') then
  begin
    Result.Hiding := TAccessorHiding.Protected_;
  end;
end;

{ TAccessorMethod }

function TAccessorMethod.Exists: Boolean;
begin
  Result := NamePos.Line >= 0;
end;

{ TAccessorProperty }

function TAccessorProperty.IsIndexed: Boolean;
begin
  Result := IndexCount > 0;
end;

function TAccessorProperty.Declaration: string;
begin
  Result := 'property ' + Name;
  if IsIndexed then
  begin
    Result := Result + '[' + IndexParameters + ']';
  end;
  Result := Result + ': ' + TypeName;
  if ReadField <> '' then
  begin
    Result := Result + ' read ' + ReadField;
  end
  else if Getter.Exists then
  begin
    Result := Result + ' read ' + Getter.Name;
  end;
  if Setter.Exists then
  begin
    Result := Result + ' write ' + Setter.Name;
  end;
  Result := Result + ';';
end;

function TAccessorProperty.Section(AChoice: TPropertySectionChoice): TMemberSection;
begin
  Result := TMemberSection.Private_;
  if Getter.Exists and (Getter.Section > Result) then
  begin
    Result := Getter.Section;
  end;
  if Setter.Exists and (Setter.Section > Result) then
  begin
    Result := Setter.Section;
  end;
  if (AChoice = TPropertySectionChoice.Public_) and (Result < TMemberSection.Public_) then
  begin
    Result := TMemberSection.Public_;
  end
  else if AChoice = TPropertySectionChoice.Published_ then
  begin
    Result := TMemberSection.Published_;
  end;
end;

{ TPropertyFromAccessors }

class function TPropertyFromAccessors.Find(ATree: TSyntaxTree; const AText: string;
  const AOptions: TPropertyFromAccessorsOptions): TArray<TAccessorProperty>;
begin
  Result := PropertiesOf(ATree, AText, ClassDecls(ATree), AOptions);
end;

class function TPropertyFromAccessors.CanHide(const AMethod: TAccessorMethod;
  const AOptions: TPropertyFromAccessorsOptions): Boolean;
var
  mTarget: TMemberSection;
begin
  Result := False;
  if not AMethod.Exists or AMethod.Virtual_ or (AOptions.Hiding = TAccessorHiding.Off) then
  begin
    Exit;
  end;
  mTarget := TMemberSection.Private_;
  if AOptions.Hiding = TAccessorHiding.Protected_ then
  begin
    mTarget := TMemberSection.Protected_;
  end;
  Result := AMethod.Section > mTarget;
end;

class function TPropertyFromAccessors.IsHeaderName(const ATokens: TArray<TPascalToken>; ANameToken: Integer): Boolean;
begin
  Result := TAccessorCalls.IsHeaderName(ATokens, ANameToken);
end;

/// <summary>Steht ALine in der Deklaration von AMethod (ab dem Namen)?</summary>
function CoversLine(const AMethod: TAccessorMethod; ALine: Integer): Boolean;
begin
  Result := AMethod.Exists and (ALine >= AMethod.NamePos.Line) and (ALine <= AMethod.LastLine);
end;

class function TPropertyFromAccessors.At(ATree: TSyntaxTree; const AText: string; ALine: Integer;
  const AOptions: TPropertyFromAccessorsOptions; out AWholeClass: Boolean): TArray<TAccessorProperty>;
var
  mItem: TAccessorProperty;
begin
  Result := nil;
  AWholeClass := False;
  // Getter und Setter stehen in der Klassendeklaration: Nur Klassen, die die Zeile enthalten, kommen infrage.
  for mItem in PropertiesOf(ATree, AText, ClassDeclsAt(ATree, ALine), AOptions) do
  begin
    if mItem.ClassLine = ALine then
    begin
      AWholeClass := True;
      Result := Result + [mItem];
    end
    else if CoversLine(mItem.Getter, ALine) or CoversLine(mItem.Setter, ALine) then
    begin
      Result := [mItem];
      Exit;
    end;
  end;
end;

class function TPropertyFromAccessors.SectionName(ASection: TMemberSection): string;
begin
  case ASection of
    TMemberSection.Private_:
      Result := 'private';
    TMemberSection.Protected_:
      Result := 'protected';
    TMemberSection.Published_:
      Result := 'published';
  else
    Result := 'public';
  end;
end;

class function TPropertyFromAccessors.Edits(ATree: TSyntaxTree; const AText: string;
  const AProperties: TArray<TAccessorProperty>; const AHidden: TArray<string>;
  const AOptions: TPropertyFromAccessorsOptions): TArray<TTextEdit>;
begin
  Result := PropertyEdits(ATree, AText, AProperties, AHidden, AOptions);
end;

class function TPropertyFromAccessors.Plural(const AName: string): string;
var
  mLast: Char;
begin
  Result := AName;
  if AName = '' then
  begin
    Exit;
  end;
  mLast := AName[Length(AName)];
  if CharInSet(mLast, ['y', 'Y']) and (Length(AName) > 1) and not CharInSet(AName[Length(AName) - 1],
    ['a', 'e', 'i', 'o', 'u', 'A', 'E', 'I', 'O', 'U']) then
  begin
    Result := Copy(AName, 1, Length(AName) - 1) + 'ies';
  end
  else if CharInSet(mLast, ['s', 'x', 'z', 'S', 'X', 'Z']) or EndsText('ch', AName) or EndsText('sh', AName) then
  begin
    Result := AName + 'es';
  end
  else
  begin
    Result := AName + 's';
  end;
end;

class function TPropertyFromAccessors.UseOf(const ATokens: TArray<TPascalToken>; ANameToken: Integer;
  AIsGetter: Boolean): TAccessorUse;
begin
  Result := TAccessorCalls.UseOf(ATokens, ANameToken, AIsGetter);
end;

class function TPropertyFromAccessors.UnclearTarget(const ATokens: TArray<TPascalToken>; ANameToken: Integer;
  out AArgument: Integer): Integer;
begin
  Result := TAccessorCalls.UnclearTarget(ATokens, ANameToken, AArgument);
end;

class function TPropertyFromAccessors.CallEdit(const ATokens: TArray<TPascalToken>; ANameToken: Integer;
  const AProperty: TAccessorProperty; AIsGetter: Boolean; out AEdits: TArray<TTextEdit>): Boolean;
begin
  Result := TAccessorCalls.CallEdit(ATokens, ANameToken, AProperty, AIsGetter, AEdits);
end;

end.
