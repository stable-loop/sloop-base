class DocsController < ApplicationController
  layout "docs"

  def index; end

  def show
    @page = params[:page].to_s
    render template: "docs/#{@page}"
  end

  def songs; end

  def repertories; end

  def add_songs_to_repertories; end

  def events; end

  def lists; end

  def projector; end

  def screen_mirroring; end

  def remote_online; end

  def remote_offline; end
end
