/// <summary>Property aus Getter und Setter: gemeinsame Typen und Hilfen der Fassade und ihrer Teile.</summary>
/// <remarks>
/// Property aus Getter und Setter (#682): gemeinsame Typen und Hilfen der Fassade und ihrer Teile .Reader,
/// .Writer und .Calls (#3901: aus Editing.Internals.PropertyFromAccessors gelöst, damit die Teile die Fassade nicht einbinden).
/// </remarks>
unit Editing.Internals.PropertyFromAccessors.Shared;

interface

uses
  Atlas.Common.Documents.Contract;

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
    /// <summary>Vorgaben: Präfixe Get, Set, Is und Has, Abschnitt wie die Zugriffsmethode, Zugriffsmethoden nicht
    /// verbergen.</summary>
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
    /// <summary>True, wenn es die Zugriffsmethode gibt (Zeile des Namens nicht negativ).</summary>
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
    /// <summary>True für eine indizierte Property (mit Indexparametern).</summary>
    function IsIndexed: Boolean;
    /// <summary>"property Caption: string read GetCaption write SetCaption;"</summary>
    function Declaration: string;
    /// <summary>Abschnitt der Property nach AChoice.</summary>
    function Section(AChoice: TPropertySectionChoice): TMemberSection;
  end;

/// <summary>Darf AMethod nach AOptions.Hiding wandern (weniger sichtbar als jetzt, nicht virtuell)?</summary>
function CanHideAccessor(const AMethod: TAccessorMethod; const AOptions: TPropertyFromAccessorsOptions): Boolean;
/// <summary>private, protected, public, published.</summary>
function SectionName(ASection: TMemberSection): string;
/// <summary>Mehrzahl eines Namens: Item → Items, Entry → Entries, Box → Boxes.</summary>
function Plural(const AName: string): string;

implementation

uses
  System.SysUtils,
  System.StrUtils;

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

{ Hilfen }

function CanHideAccessor(const AMethod: TAccessorMethod;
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

function SectionName(ASection: TMemberSection): string;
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

function Plural(const AName: string): string;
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

end.
