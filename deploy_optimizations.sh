#!/bin/bash

# Livora App Optimization Deployment Script
# This script deploys database indexes, security rules, and Firebase Functions

echo "🚀 Starting Livora App Optimization Deployment..."

# Check if Firebase CLI is installed
if ! command -v firebase &> /dev/null; then
    echo "❌ Firebase CLI is not installed. Please install it first:"
    echo "npm install -g firebase-tools"
    exit 1
fi

# Check if user is logged in to Firebase
if ! firebase projects:list &> /dev/null; then
    echo "❌ Not logged in to Firebase. Please login first:"
    echo "firebase login"
    exit 1
fi

echo "✅ Firebase CLI is ready"

# Deploy Firestore indexes
echo "📊 Deploying Firestore indexes..."
firebase deploy --only firestore:indexes

if [ $? -eq 0 ]; then
    echo "✅ Firestore indexes deployed successfully"
else
    echo "❌ Failed to deploy Firestore indexes"
    exit 1
fi

# Deploy Firestore security rules
echo "🔒 Deploying Firestore security rules..."
firebase deploy --only firestore:rules

if [ $? -eq 0 ]; then
    echo "✅ Firestore security rules deployed successfully"
else
    echo "❌ Failed to deploy Firestore security rules"
    exit 1
fi

# Deploy Realtime Database rules
echo "🔒 Deploying Realtime Database rules..."
firebase deploy --only database

if [ $? -eq 0 ]; then
    echo "✅ Realtime Database rules deployed successfully"
else
    echo "❌ Failed to deploy Realtime Database rules"
    exit 1
fi

# Deploy Firebase Functions
echo "⚡ Deploying Firebase Functions..."
cd functions
npm install
cd ..
firebase deploy --only functions

if [ $? -eq 0 ]; then
    echo "✅ Firebase Functions deployed successfully"
else
    echo "❌ Failed to deploy Firebase Functions"
    exit 1
fi

echo ""
echo "🎉 All optimizations deployed successfully!"
echo ""
echo "📋 Deployment Summary:"
echo "  ✅ Firestore indexes deployed"
echo "  ✅ Firestore security rules deployed"
echo "  ✅ Realtime Database rules deployed"
echo "  ✅ Firebase Functions deployed"
echo ""
echo "🔍 Next Steps:"
echo "  1. Monitor Firebase Console for index building progress"
echo "  2. Test the app with the new optimizations"
echo "  3. Monitor performance metrics in Firebase Performance"
echo "  4. Check for any errors in Firebase Functions logs"
echo ""
echo "📊 Performance Monitoring:"
echo "  - Firestore indexes may take a few minutes to build"
echo "  - Monitor query performance in Firebase Console"
echo "  - Check function execution times and costs"
echo ""
echo "🚀 Your Livora app is now optimized for production!"
