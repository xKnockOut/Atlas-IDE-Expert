/// <summary>Fähigkeit eines Trackers, Tags aufzulisten, zu setzen und danach zu suchen (#3803).</summary>
/// <remarks>
/// Optional am Anbieter (Supports). YouTrack kennt Tags, GitHub Labels; die
/// Oberfläche ist dieselbe. Alle Aufrufe laufen im Hintergrund, zum Schreiben muss
/// der Transport IAtlasCiSend unterstützen.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.TagAccess;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

type
  /// <summary>Tags eines Trackers.</summary>
  IAtlasTrackerTags = interface
    ['{6B0E7C52-93B4-4C0A-8D1F-2E7A5C9F4B31}']
    /// <summary>Tags, die der angemeldete Benutzer verwenden darf, bzw. die Labels des Repositorys; mit Note.
    /// </summary>
    function Tags(const ACall: TAtlasTrackerCall; out ATags: TArray<TAtlasIssueTag>;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Setzt ATag am Issue AKey (ASet) bzw. entfernt es; andere Tags bleiben.</summary>
    function SetTag(const ACall: TAtlasTrackerCall; const AKey: string; const ATag: TAtlasIssueTag;
      ASet: Boolean): TAtlasTrackerWriteResult;
    /// <summary>Suchtext „nur Issues mit diesem Tag“ in der Sprache des Trackers.</summary>
    function TagQuery(const ATag: TAtlasIssueTag): string;
  end;

implementation

end.
