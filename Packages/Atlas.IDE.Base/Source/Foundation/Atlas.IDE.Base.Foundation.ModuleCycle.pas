/// <summary>Vertrag von Base: ein Modul in der laufenden IDE abmelden, wieder anmelden und mit vorher vergleichen.
/// </summary>
/// <remarks>
/// Module dürfen jederzeit kommen und gehen (Modulregel 2), und nach dem Abmelden erreicht nichts mehr das Modul
/// (Regel 3). Der Selbsttest „Entladen“ (#3926) prüft beides an der laufenden IDE und braucht dafür Base: Abgemeldet und
/// angemeldet wird auf demselben Weg wie beim Entladen und Laden des Packages, nur bleibt dessen Code geladen. So lässt
/// sich zählen, was danach noch ankommt, statt dass die IDE abstürzt.
/// Base stellt IAtlasModuleCycle bereit und kennt weiter keine Modulnamen (Regel 9): Die Kennungen kommen aus den
/// Anmeldungen. Nur im Hauptthread und nie aus einem Aufruf des Moduls heraus, das gerade abgemeldet wird.</remarks>
unit Atlas.IDE.Base.Foundation.ModuleCycle;

interface

uses
  Atlas.Plugin.Diagnostics.Contract.LateCalls;

type
{$SCOPEDENUMS ON}
  /// <summary>Ergebnis eines Schritts: ausgeführt, Kennung unbekannt, schon in diesem Zustand oder gescheitert (der
  /// Grund steht im Protokoll).</summary>
  TAtlasModuleStep = (Done, Unknown, Unchanged, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Ab- und Anmelden von Modulen in der laufenden IDE.</summary>
  IAtlasModuleCycle = interface
    ['{D27D1A6B-7C3F-4F0B-A7B4-51E6C98F2D13}']
    /// <summary>Kennungen aller Module, die sich so ab- und anmelden lassen, in der Reihenfolge ihres Ladens; auch
    /// die gerade abgemeldeten.</summary>
    function Modules: TArray<string>;
    /// <summary>Ist das Modul AModuleId gerade angemeldet?</summary>
    function IsLoaded(const AModuleId: string): Boolean;
    /// <summary>Merkt den Zustand des Moduls und meldet es ab; danach zählt jeder Aufruf in sein Package.</summary>
    function Unload(const AModuleId: string): TAtlasModuleStep;
    /// <summary>Beendet das Zählen und meldet das Modul wieder an.</summary>
    function Load(const AModuleId: string): TAtlasModuleStep;
    /// <summary>Aufrufe, die das Modul zwischen Unload und Load erreichten; solange es abgemeldet ist, die bisherigen.
    /// </summary>
    function LateCalls(const AModuleId: string): TArray<TAtlasLateCall>;
    /// <summary>Unterschiede zum Zustand vor dem letzten Unload, je Unterschied eine Zeile („missing part Notes“);
    /// leer = wie vorher oder nie abgemeldet.</summary>
    function Changes(const AModuleId: string): TArray<string>;
  end;

implementation

end.
