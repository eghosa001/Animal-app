from django.urls import path

from .views import (
    DemoListingDetailView, DemoListingsView,
    DemoOverviewView, DemoVideosView,
)

urlpatterns = [
    path("", DemoOverviewView.as_view(), name="demo-overview"),
    path("videos/", DemoVideosView.as_view(), name="demo-videos"),
    path("listings/", DemoListingsView.as_view(), name="demo-listings"),
    path("listings/<uuid:listing_id>/", DemoListingDetailView.as_view(),
         name="demo-listing-detail"),
]
