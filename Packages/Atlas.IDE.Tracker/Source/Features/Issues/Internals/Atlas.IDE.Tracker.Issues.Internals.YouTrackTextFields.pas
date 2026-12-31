/// <summary>Textfelder eines YouTrack-Issues (#3640) lesen und eines davon zurückschreiben.</summary>
/// <remarks>
/// - Lesen: customFields($type,id,name,value(text)); nur Felder vom Typ TextIssueCustomField, in der Reihenfolge von
///   YouTrack. Ein leeres Feld hat value = null.
/// - Schreiben: POST &lt;url&gt;/api/issues/&lt;Kennung&gt; mit genau einem Feld in customFields; alle anderen Felder
///   und die Beschreibung bleiben unberührt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackTextFields;

interface

uses
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Plugin.CiBuild.Contract;

type
  /// <summary>Textfelder bei YouTrack.</summary>
  TAtlasYouTrackTextFields = class
  public const
    /// <summary>$type eines Textfelds.</summary>
    cTypeName = 'TextIssueCustomField';
    /// <summary>Felder der Abfrage vor dem Schreiben.</summary>
    cFields = 'idReadable,customFields($type,id,name,value(text))';
  public
    /// <summary>Textfelder des Issues AIssue, je Text höchstens AMaxText Zeichen (0 = ungekürzt); leere mit Text ''.
    /// </summary>
    class function OfIssue(AIssue: TJSONObject; AMaxText: Integer): TArray<TAtlasTrackerTextField>; static;
    /// <summary>Inhalt, der das Feld AName auf AText setzt; '' leert es.</summary>
    class function Json(const AName, AText: string): string; static;
    /// <summary>Aktueller, ungekürzter Text des Felds AName von AKey. False mit AError, wenn er nicht gelesen werden
    /// konnte, das Feld fehlt oder länger als TAtlasTrackerDetails.cMaxDescription ist.</summary>
    class function Read(const ACall: TAtlasTrackerCall; const AKey, AName: string; out AText: string;
      out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Feld AName von AKey durch AText ersetzen. False mit AError; ohne Schreibrecht Unauthorized.</summary>
    class function Write(const ACall: TAtlasTrackerCall; const AKey, AName, AText: string;
      out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.TextFields,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi;

/// <summary>Inhalt des Textfelds AField; '' bei null.</summary>
function TextOf(AField: TJSONObject): string;
var
  mValue: TJSONValue;
begin
  Result := '';
  mValue := AField.Values['value'];
  if mValue is TJSONObject then
  begin
    Result := TJsonRead.Text(TJSONObject(mValue), 'text');
  end;
end;

{ TAtlasYouTrackTextFields }

class function TAtlasYouTrackTextFields.OfIssue(AIssue: TJSONObject; AMaxText: Integer):
  TArray<TAtlasTrackerTextField>;
var
  mField: TJSONObject;
  mName, mText: string;
begin
  Result := nil;
  for mField in TJsonRead.Objects(AIssue, 'customFields') do
  begin
    mName := Trim(TJsonRead.Text(mField, 'name'));
    if (mName <> '') and (TJsonRead.Text(mField, '$type') = cTypeName) then
    begin
      mText := TextOf(mField);
      if AMaxText > 0 then
      begin
        mText := Copy(mText, 1, AMaxText);
      end;
      Result := Result + [TAtlasTrackerTextField.Create(mName, mText)];
    end;
  end;
end;

class function TAtlasYouTrackTextFields.Json(const AName, AText: string): string;
var
  mRoot, mField, mText: TJSONObject;
  mFields: TJSONArray;
begin
  mRoot := TJSONObject.Create;
  try
    mFields := TJSONArray.Create;
    mRoot.AddPair('customFields', mFields);
    mField := TJSONObject.Create;
    mFields.AddElement(mField);
    mField.AddPair('name', AName);
    mField.AddPair('$type', cTypeName);
    if AText = '' then
    begin
      mField.AddPair('value', TJSONNull.Create);
    end
    else
    begin
      mText := TJSONObject.Create;
      mField.AddPair('value', mText);
      mText.AddPair('text', AText);
    end;
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

/// <summary>Textfeld AName aus der Antwort AJson; False ohne Issue bzw. ohne das Feld oder bei zu langem Text.
/// </summary>
function FieldOf(const AJson, AName: string; out AText: string): Boolean;
var
  mValue: TJSONValue;
begin
  AText := '';
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := (mValue is TJSONObject) and (TJsonRead.Text(TJSONObject(mValue), 'idReadable') <> '') and
      TAtlasIssueTextFields.Find(TAtlasYouTrackTextFields.OfIssue(TJSONObject(mValue), 0), AName, AText) and
      (Length(AText) <= TAtlasTrackerDetails.cMaxDescription);
  finally
    mValue.Free;
  end;
  if not Result then
  begin
    AText := '';
  end;
end;

class function TAtlasYouTrackTextFields.Read(const ACall: TAtlasTrackerCall; const AKey, AName: string;
  out AText: string; out AError: TAtlasCiFetchError): Boolean;
var
  mUrl, mJson: string;
  mStatus: Integer;
begin
  AText := '';
  Result := False;
  AError := TAtlasCiFetchError.NotConfigured;
  mUrl := TAtlasYouTrackApi.IssueUrl(ACall.Target, AKey, cFields);
  if (mUrl = '') or (ACall.Transport = nil) then
  begin
    Exit;
  end;
  AError := TAtlasCiFetchError.None;
  if not ACall.Transport.Get(mUrl, ACall.TimeoutMs, mStatus, mJson, AError) then
  begin
    Exit;
  end;
  if mStatus <> TAtlasHttpStatus.cOk then
  begin
    AError := TAtlasYouTrackApi.ErrorOfStatus(mStatus);
    Exit;
  end;
  Result := FieldOf(mJson, AName, AText);
  if not Result then
  begin
    AError := TAtlasCiFetchError.Invalid;
  end;
end;

class function TAtlasYouTrackTextFields.Write(const ACall: TAtlasTrackerCall; const AKey, AName, AText: string;
  out AError: TAtlasCiFetchError): Boolean;
var
  mUrl: string;
  mSend: IAtlasCiSend;
  mResponse: TAtlasCiResponse;
begin
  Result := False;
  AError := TAtlasCiFetchError.NotConfigured;
  mUrl := TAtlasYouTrackApi.IssueUrl(ACall.Target, AKey, 'idReadable');
  if (mUrl = '') or not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit;
  end;
  if Length(AText) > TAtlasTrackerDetails.cMaxDescription then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  if not mSend.Send('POST', mUrl, Json(AName, AText), ACall.TimeoutMs, mResponse) then
  begin
    AError := mResponse.Error;
    Exit;
  end;
  AError := TAtlasCiFetchError.None;
  Result := mResponse.Status = TAtlasHttpStatus.cOk;
  if not Result then
  begin
    AError := TAtlasYouTrackApi.ErrorOfStatus(mResponse.Status);
  end;
end;

end.
