/// <summary>Texte der Seite Issue-Tracker aus Ablauf, Prüfung, Zuordnungen und Vorlagen des Features.</summary>
/// <remarks>
/// Setzt IAtlasTrackerSettingsTexts um; jede Methode reicht an ihren Rechenkern weiter.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.SettingsTexts;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.SettingsTexts,
  Atlas.IDE.Tracker.Issues.Contract.Templates;

type
  /// <summary>Setzt IAtlasTrackerSettingsTexts um.</summary>
  TAtlasTrackerSettingsTexts = class(TInterfacedObject, IAtlasTrackerSettingsTexts)
  public
    /// <inheritdoc/>
    function EndComment(const AStored: string; AEnglish: Boolean): string;
    /// <inheritdoc/>
    function ReviewComment(const AStored: string; AEnglish: Boolean): string;
    /// <inheritdoc/>
    function SplitPaths(const AText: string): TArray<string>;
    /// <inheritdoc/>
    function Templates(const AProvider, ALanguage: string): TArray<TAtlasTrackerTemplate>;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.Projects,
  Atlas.IDE.Tracker.Issues.Internals.Review,
  Atlas.IDE.Tracker.Issues.Internals.Templates,
  Atlas.IDE.Tracker.Issues.Internals.Workflow;

{ TAtlasTrackerSettingsTexts }

function TAtlasTrackerSettingsTexts.EndComment(const AStored: string; AEnglish: Boolean): string;
begin
  Result := TAtlasTrackerWorkflow.EndCommentFor(AStored, AEnglish);
end;

function TAtlasTrackerSettingsTexts.ReviewComment(const AStored: string; AEnglish: Boolean): string;
begin
  Result := TAtlasTrackerReview.CommentFor(AStored, AEnglish);
end;

function TAtlasTrackerSettingsTexts.SplitPaths(const AText: string): TArray<string>;
begin
  Result := TAtlasTrackerProjects.SplitPaths(AText);
end;

function TAtlasTrackerSettingsTexts.Templates(const AProvider, ALanguage: string): TArray<TAtlasTrackerTemplate>;
begin
  Result := TAtlasTrackerTemplates.Templates(AProvider, ALanguage);
end;

end.
