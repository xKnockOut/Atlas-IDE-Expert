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
//   - Teile (#3096): .Reader liest die Klassen, .Writer schreibt die Änderungen, .Calls stellt Aufrufe um;
//     gemeinsame Typen in .Shared (#3901).

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.PropertyFromAccessors.Shared;

type
  TMemberSection = Editing.PropertyFromAccessors.Shared.TMemberSection;
  TPropertySectionChoice = Editing.PropertyFromAccessors.Shared.TPropertySectionChoice;
  TAccessorHiding = Editing.PropertyFromAccessors.Shared.TAccessorHiding;
  TReplaceCalls = Editing.PropertyFromAccessors.Shared.TReplaceCalls;
  TAccessorUse = Editing.PropertyFromAccessors.Shared.TAccessorUse;
  TPropertyFromAccessorsOptions = Editing.PropertyFromAccessors.Shared.TPropertyFromAccessorsOptions;
  TAccessorMethod = Editing.PropertyFromAccessors.Shared.TAccessorMethod;
  TAccessorProperty = Editing.PropertyFromAccessors.Shared.TAccessorProperty;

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

{ TPropertyFromAccessors }

class function TPropertyFromAccessors.Find(ATree: TSyntaxTree; const AText: string;
  const AOptions: TPropertyFromAccessorsOptions): TArray<TAccessorProperty>;
begin
  Result := PropertiesOf(ATree, AText, ClassDecls(ATree), AOptions);
end;

class function TPropertyFromAccessors.CanHide(const AMethod: TAccessorMethod;
  const AOptions: TPropertyFromAccessorsOptions): Boolean;
begin
  Result := CanHideAccessor(AMethod, AOptions);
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
  Result := Editing.PropertyFromAccessors.Shared.SectionName(ASection);
end;

class function TPropertyFromAccessors.Edits(ATree: TSyntaxTree; const AText: string;
  const AProperties: TArray<TAccessorProperty>; const AHidden: TArray<string>;
  const AOptions: TPropertyFromAccessorsOptions): TArray<TTextEdit>;
begin
  Result := PropertyEdits(ATree, AText, AProperties, AHidden, AOptions);
end;

class function TPropertyFromAccessors.Plural(const AName: string): string;
begin
  Result := Editing.PropertyFromAccessors.Shared.Plural(AName);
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
