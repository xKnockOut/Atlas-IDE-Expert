/// <summary>Was der Vertrag Bekannte Fehler (Base, Exception-Halt) vom Tracker braucht.</summary>
/// <remarks>
/// Bekannte Fehler beim Exception-Halt (#2460): was der Vertrag Atlas.IDE.Base.Foundation.KnownErrors vom Tracker
/// braucht. Umgesetzt in Atlas.IDE.Tracker.Issues.Internals.KnownErrorSearch, für den Debugger erfüllt von
/// Atlas.IDE.Tracker.Adapters.KnownErrors.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.KnownErrors;

interface

uses
  Atlas.Plugin.KnownErrors.Contract;

type
  IAtlasTrackerKnownErrors = interface
    ['{FF4A8822-D5AD-4406-B447-DC09EC171DAE}']
    /// <summary>Treffer zu AReport aus dem Zwischenspeicher, sonst Suche im Hintergrund.</summary>
    function Lookup(const AReport: TAtlasDebugExceptionReport): TAtlasKnownErrorsResult;
    /// <summary>AAction für das Issue AKey zu AReport ausführen.</summary>
    procedure Run(AAction: TAtlasKnownErrorAction; const AReport: TAtlasDebugExceptionReport; const AKey: string);
  end;

implementation

end.
