/// <summary>Die Texte zum Fall von „Fehlalarm melden …“ für den Dialog.</summary>
/// <remarks>IAtlasFalseAlarmText (#2604) über TAtlasFalseAlarmReport (Atlas.IDE.Rules.FalseAlarm.Internals.Report). Die
/// Shell reicht sie dem Melder als TAtlasFalseAlarmServices.Text herein.</remarks>
unit Atlas.IDE.Rules.FalseAlarm.Providers.Text;

interface

uses
  Atlas.IDE.Rules.FalseAlarm.Contract;

type
  /// <summary>Die Texte zum Fall für den Dialog (IAtlasFalseAlarmText über TAtlasFalseAlarmReport).</summary>
  TAtlasFalseAlarmReportText = class(TInterfacedObject, IAtlasFalseAlarmText)
  public
    /// <inheritdoc/>
    function HasCase(const AFound: TAtlasFalseAlarmCase): Boolean;
    /// <inheritdoc/>
    function Summary(const ARule: string; const AFound: TAtlasFalseAlarmCase): string;
    /// <inheritdoc/>
    function Body(const ADraft: TAtlasFalseAlarmDraft): string;
    /// <inheritdoc/>
    function FileName(const ARule: string): string;
    /// <inheritdoc/>
    function IssueUrl(const ABaseUrl: string; const ADraft: TAtlasFalseAlarmDraft): string;
  end;

implementation

uses
  Atlas.IDE.Rules.FalseAlarm.Internals.Report;

{ TAtlasFalseAlarmReportText }

function TAtlasFalseAlarmReportText.HasCase(const AFound: TAtlasFalseAlarmCase): Boolean;
begin
  Result := TAtlasFalseAlarmReport.HasCase(AFound);
end;

function TAtlasFalseAlarmReportText.Summary(const ARule: string; const AFound: TAtlasFalseAlarmCase): string;
begin
  Result := TAtlasFalseAlarmReport.Summary(ARule, AFound);
end;

function TAtlasFalseAlarmReportText.Body(const ADraft: TAtlasFalseAlarmDraft): string;
begin
  Result := TAtlasFalseAlarmReport.Body(ADraft);
end;

function TAtlasFalseAlarmReportText.FileName(const ARule: string): string;
begin
  Result := TAtlasFalseAlarmReport.FileName(ARule);
end;

function TAtlasFalseAlarmReportText.IssueUrl(const ABaseUrl: string; const ADraft: TAtlasFalseAlarmDraft): string;
begin
  Result := TAtlasFalseAlarmReport.IssueUrl(ABaseUrl, ADraft);
end;

end.
