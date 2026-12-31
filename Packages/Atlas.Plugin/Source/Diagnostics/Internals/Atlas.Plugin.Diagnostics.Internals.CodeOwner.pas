/// <summary>Zu welchem Package und welcher Methode der Code hinter einer Methodenreferenz gehört.</summary>
/// <remarks>
/// Eine anonyme Methode ist eine Schnittstelle, deren Klasse der Compiler
/// anlegt. Ihre Schnittstellentabelle nennt die Adresse des Codes und damit das
/// Package, ihr Klassenname die umgebende Methode („TMinimap.Tick$1$ActRec“).
/// Beides steht ohne Map-Datei fest. Für eine Methode, die als Methodenreferenz
/// übergeben wird, ist es die Methode, in der sie übergeben wurde.
/// Genutzt von TAtlasMainThread (Einträge eines entladenen Moduls verwerfen),
/// der Hauptthread-Zeit je Modul (TAtlasModuleTime, #3925) und TAtlasLateCalls
/// (Aufrufe nach dem Abmelden, #3926).
/// </remarks>
unit Atlas.Plugin.Diagnostics.Internals.CodeOwner;

interface

type
  /// <summary>Package und Methode zu einer Methodenreferenz.</summary>
  TAtlasCodeOwner = record
  public
    /// <summary>Adresse der ersten eigenen Methode hinter AReference: bei einer Methodenreferenz ihr Code, bei einer
    /// Variablen eines Interface-Typs dessen erste Methode. 0 ohne.</summary>
    class function CodeOf(const AReference): NativeUInt; static;
    /// <summary>Modul (HInstance), in dem CodeOf liegt; 0 ohne.</summary>
    class function ModuleOf(const AReference): NativeUInt; static;
    /// <summary>Name der Methode, die die Methodenreferenz AReference anlegte; '' ohne Namen.</summary>
    class function EntryName(const AReference): string; static;
    /// <summary>Methode aus dem Klassennamen einer anonymen Methode („TMinimap.Tick$1$ActRec“ wird
    /// „TMinimap.Tick“); ein Name ohne „$“ bleibt, einer, der damit beginnt, gibt ''.</summary>
    class function RoutineName(const AClassName: string): string; static;
    /// <summary>Name des Packages zur Datei AFileName ohne Ordner, Endung und Versionsziffern
    /// („Atlas.IDE.Editor370.bpl“ wird „Atlas.IDE.Editor“).</summary>
    class function PackageName(const AFileName: string): string; static;
  end;

implementation

uses
  System.SysUtils;

const
  /// <summary>Platz der Methode Invoke in der Schnittstellentabelle einer anonymen Methode (nach QueryInterface,
  /// _AddRef und _Release).</summary>
  cInvokeSlot = 3;
  /// <summary>Beginnt im Klassennamen einer anonymen Methode den vom Compiler angehängten Teil.</summary>
  cCompilerMark = '$';

type
  TCodeTable = array[0..cInvokeSlot] of Pointer;
  PCodeTable = ^TCodeTable;

{ TAtlasCodeOwner }

class function TAtlasCodeOwner.CodeOf(const AReference): NativeUInt;
var
  mInstance: Pointer;
  mTable: PCodeTable;
begin
  Result := 0;
  mInstance := Pointer(AReference);
  if mInstance = nil then
  begin
    Exit;
  end;
  // Invoke liegt im Modul, das die anonyme Methode übersetzt hat. Ebenso liegt die erste eigene Methode jedes
  // Interfaces im Modul der Klasse, die es umsetzt.
  mTable := PPointer(mInstance)^;
  Result := NativeUInt(mTable^[cInvokeSlot]);
end;

class function TAtlasCodeOwner.ModuleOf(const AReference): NativeUInt;
var
  mCode: NativeUInt;
begin
  Result := 0;
  mCode := CodeOf(AReference);
  if mCode <> 0 then
  begin
    Result := NativeUInt(FindHInstance(Pointer(mCode)));
  end;
end;

class function TAtlasCodeOwner.EntryName(const AReference): string;
var
  mInstance: Pointer;
  mObject: TObject;
begin
  Result := '';
  mInstance := Pointer(AReference);
  if mInstance = nil then
  begin
    Exit;
  end;
  mObject := IInterface(mInstance) as TObject;
  Result := RoutineName(mObject.ClassName);
end;

class function TAtlasCodeOwner.RoutineName(const AClassName: string): string;
var
  mMark: Integer;
begin
  Result := AClassName;
  mMark := Pos(cCompilerMark, AClassName);
  if mMark > 0 then
  begin
    Result := Copy(AClassName, 1, mMark - 1);
  end;
end;

class function TAtlasCodeOwner.PackageName(const AFileName: string): string;
var
  mLength: Integer;
begin
  Result := ChangeFileExt(ExtractFileName(AFileName), '');
  mLength := Length(Result);
  while (mLength > 1) and CharInSet(Result[mLength], ['0'..'9']) do
  begin
    Dec(mLength);
  end;
  SetLength(Result, mLength);
end;

end.
