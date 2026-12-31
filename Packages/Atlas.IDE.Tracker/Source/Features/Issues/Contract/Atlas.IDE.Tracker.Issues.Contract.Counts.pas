/// <summary>Vertrag für Trefferzahlen, ohne die Issues zu laden (#2440).</summary>
/// <remarks>
/// Zahl hinter jeder Abfrage der Klappliste und Hinweis „N offene Issues
/// erwähnen diese Unit“ im Editor. Der Vertrag kennt weder „Meine Issues“ noch
/// den Editor, damit auch Versionen und Berichte zählen können.
/// YouTrack zählt im Hintergrund und antwortet bis dahin mit -1; der Anbieter
/// fragt dann höchstens dreimal nach.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Counts;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

const
  /// <summary>Zahl unbekannt: noch nicht gefragt oder der Tracker zählt noch.</summary>
  cAtlasCountUnknown = -1;

type
  /// <summary>Offene Issues, die einen Text erwähnen.</summary>
  TAtlasMentionCount = record
    /// <summary>Anzahl; cAtlasCountUnknown, wenn der Tracker noch zählt.</summary>
    Count: Integer;
    /// <summary>Kennungen der ersten Treffer, höchstens so viele wie gefragt.</summary>
    Keys: TArray<string>;
    /// <summary>Zahl mit Kennungen.</summary>
    class function Create(ACount: Integer; const AKeys: TArray<string>): TAtlasMentionCount; static;
  end;

  /// <summary>Issues zählen (optional, über Supports am Anbieter); beides läuft im Hintergrund.</summary>
  IAtlasTrackerIssueCounts = interface
    ['{7E94C0B8-2D1F-4A63-9B75-E8C1A05F3D29}']
    /// <summary>Zählt die Treffer von ACall.Target.Query im Projekt; ohne Abfrage die der Vorgabe. True mit
    /// cAtlasCountUnknown, wenn der Tracker auch nach dem Nachfragen noch zählt.</summary>
    function CountIssues(const ACall: TAtlasTrackerCall; out ACount: Integer;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Zählt die offenen Issues des Projekts, die AText wörtlich erwähnen, und liest die Kennungen der
    /// ersten AMaxKeys.</summary>
    function CountMentions(const ACall: TAtlasTrackerCall; const AText: string; AMaxKeys: Integer;
      out ACount: TAtlasMentionCount; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Suchtext für IAtlasTrackerProvider.Search, der dieselben Issues findet wie CountMentions; das
    /// Projekt setzt Search selbst davor. '' ohne Text.</summary>
    function MentionText(const AText: string): string;
  end;

implementation

{ TAtlasMentionCount }

class function TAtlasMentionCount.Create(ACount: Integer; const AKeys: TArray<string>): TAtlasMentionCount;
begin
  Result.Count := ACount;
  Result.Keys := AKeys;
end;

end.
